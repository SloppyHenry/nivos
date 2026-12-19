import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';
import 'eauto.dart';

/// Charging stations: nearest to the car first, start and stop charging. The car has to stand
/// at the station; the server takes the price for what the cash buys in advance and gives back
/// what was not charged.
class LadenApp extends StatefulWidget {
  const LadenApp({super.key});

  @override
  State<LadenApp> createState() => _LadenState();
}

class _LadenState extends State<LadenApp> with Sekundentakt {
  @override
  void beimOeffnen() {
    final n = context.nivos;
    if (n.zustand.plan.isEmpty) n.anfragen('stadtplan_holen');
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final auto = z.auto;
    if (z.plan.isEmpty) {
      return Center(
        child: Text(context.t(z.fehler.isNotEmpty ? z.fehler : 'Lade Karte …')),
      );
    }
    final abstand = (z.tarif['lade_abstand_m'] as num?)?.toDouble() ?? 15;
    final saeulen = [...z.saeulen]
      ..sort((a, b) => abstandM(a, auto).compareTo(abstandM(b, auto)));
    final max = Zustand.zahl(auto['akku_max']);
    final fehlt = max - z.whJetzt(n.jetzt());
    final l = z.ladung;
    final zehntel = Zustand.zahl(z.tarif['preis_zehntel_kwh']);
    return ListView(
      children: [
        if (z.fehler.isNotEmpty) ListTile(title: Text(z.fehler)),
        ListTile(
          title: Text(
            '${context.geldDezimal(zehntel / 10)} / kWh',
            key: const Key('laden_tarif'),
          ),
          subtitle: Text(
            auto.isEmpty
                ? context.t('Du hast kein E-Auto')
                : '${context.t('Voll laden')}: ${context.geld(z.preis(fehlt))} · ${context.t('Bargeld')} ${context.geld(z.bar)}',
          ),
        ),
        if (l.isNotEmpty) _laufend(context, z, max),
        for (final s in saeulen) _saeule(context, s, abstand),
      ],
    );
  }

  Widget _laufend(BuildContext context, Zustand z, int max) {
    final l = z.ladung;
    final start = Zustand.zahl(l['wh_start']);
    final ziel = Zustand.zahl(l['wh_ziel']);
    final jetzt = z.whJetzt(context.nivos.jetzt());
    final fortschritt = ziel > start ? (jetzt - start) / (ziel - start) : 1.0;
    return Card(
      key: const Key('laden_laeuft'),
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${context.t('Lädt')} · ${jetzt * 100 ~/ (max < 1 ? 1 : max)} % → ${ziel * 100 ~/ (max < 1 ? 1 : max)} %',
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: fortschritt.clamp(0, 1),
              color: Neon.cyan,
              minHeight: 8,
            ),
            const SizedBox(height: 8),
            Text(
              '${context.t('bisher')} ${context.geld(z.preis(jetzt - start))} / ${context.geld(Zustand.zahl(l['bezahlt']))}',
            ),
            const SizedBox(height: 8),
            FilledButton.tonal(
              key: const Key('laden_stopp'),
              onPressed: () => context.nivos.anfragen('laden_beenden'),
              child: Text(context.t('Laden beenden')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _saeule(BuildContext context, Map<String, dynamic> s, double abstand) {
    final n = context.nivos;
    final z = n.zustand;
    final auto = z.auto;
    final weg = abstandM(s, auto);
    final hier = auto['abgestellt'] == true && weg <= abstand;
    final laedtHier = z.ladung['saeule'] == s['id'];
    return ListTile(
      key: Key('saeule_${s['id']}'),
      leading: Icon(
        Icons.ev_station,
        color: laedtHier
            ? Neon.cyan
            : hier
            ? Neon.gruen
            : Neon.textMatt,
      ),
      title: Text('${s['name']}'),
      subtitle: Text(
        hier
            ? context.t('Dein Auto steht hier')
            : '${context.strecke(weg)} ${context.t('vom Auto')}',
      ),
      trailing: hier && z.ladung.isEmpty
          ? FilledButton(
              key: Key('laden_${s['id']}'),
              onPressed: () => n.anfragen('laden_starten', {'saeule': s['id']}),
              child: Text(context.t('Laden')),
            )
          : IconButton(
              key: Key('hin_${s['id']}'),
              tooltip: context.t('Hinführen'),
              icon: const Icon(Icons.navigation),
              onPressed: () => n.anfragen('navi_ziel', {
                'x': s['x'],
                'z': s['z'],
                'name': s['name'],
              }),
            ),
    );
  }
}
