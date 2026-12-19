import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Taxi: pick a goal (the Navi goal, your car, your homes), see the fare and order. The server
/// checks that you stand on foot at the kerb in the game; the taxi then drives up there and E
/// gets you in. Only while you play on the PC.
class TaxiApp extends StatefulWidget {
  const TaxiApp({super.key});

  @override
  State<TaxiApp> createState() => _TaxiState();
}

class _Ziel {
  const _Ziel(this.schluessel, this.name, this.icon, this.x, this.z);
  final String schluessel;
  final String name;
  final IconData icon;
  final num x;
  final num z;
}

class _TaxiState extends State<TaxiApp> {
  _Ziel? _gewaehlt;

  List<_Ziel> _ziele(BuildContext context, Zustand z) {
    final out = <_Ziel>[];
    final navi = Zustand.karte(z.navi['ziel']);
    if (navi['x'] is num && navi['z'] is num) {
      out.add(
        _Ziel(
          'navi',
          '${navi['name'] ?? context.t('Navi-Ziel')}',
          Icons.navigation,
          navi['x'] as num,
          navi['z'] as num,
        ),
      );
    }
    final auto = z.auto;
    if (auto['abgestellt'] == true && auto['x'] is num && auto['z'] is num) {
      out.add(
        _Ziel(
          'auto',
          context.t('Mein Auto'),
          Icons.electric_car,
          auto['x'] as num,
          auto['z'] as num,
        ),
      );
    }
    for (final i in Zustand.liste(z.leben['immobilien'])) {
      if (i['x'] is num && i['z'] is num) {
        out.add(
          _Ziel(
            'heim_${i['id']}',
            '${i['typ'] ?? context.t('Zuhause')}',
            Icons.home,
            i['x'] as num,
            i['z'] as num,
          ),
        );
      }
    }
    return out;
  }

  void _fragen(_Ziel ziel) {
    setState(() => _gewaehlt = ziel);
    final n = context.nivos;
    n.zustand.taxiAngebot = {};
    n.anfragen('taxi_angebot', {'x': ziel.x, 'z': ziel.z});
  }

  void _bestellen(_Ziel ziel) => context.nivos.anfragen('taxi_fahrt', {
    'x': ziel.x,
    'z': ziel.z,
    'name': ziel.name,
  });

  @override
  Widget build(BuildContext context) {
    final z = context.nivos.zustand;
    final ziele = _ziele(context, z);
    final gewaehlt = _gewaehlt;
    final angebot = z.taxiAngebot;
    return ListView(
      children: [
        if (z.taxiFahrt.isNotEmpty) _bezahlt(context, z.taxiFahrt),
        ListTile(
          title: Text(context.t('Wohin?')),
          subtitle: Text(
            context.t(
              'Stell dich im Spiel zu Fuß an den Straßenrand. Das Taxi kommt dorthin.',
            ),
          ),
        ),
        if (z.fehler.isNotEmpty && gewaehlt != null)
          ListTile(
            key: const Key('taxi_fehler'),
            leading: const Icon(Icons.info_outline, color: Neon.pink),
            title: Text(z.fehler),
          ),
        if (ziele.isEmpty)
          ListTile(
            title: Text(
              context.t(
                'Setz im Navi ein Ziel, dann kannst du hier hinfahren.',
              ),
            ),
          ),
        for (final ziel in ziele)
          ListTile(
            key: Key('taxi_ziel_${ziel.schluessel}'),
            leading: Icon(
              ziel.icon,
              color: gewaehlt?.schluessel == ziel.schluessel
                  ? Neon.gelb
                  : Neon.textMatt,
            ),
            title: Text(ziel.name),
            selected: gewaehlt?.schluessel == ziel.schluessel,
            onTap: () => _fragen(ziel),
          ),
        if (gewaehlt != null && angebot.isNotEmpty)
          _angebot(context, gewaehlt, angebot, z.bar),
      ],
    );
  }

  Widget _angebot(
    BuildContext context,
    _Ziel ziel,
    Map<String, dynamic> a,
    int bar,
  ) {
    final preis = Zustand.zahl(a['preis']);
    final reicht = bar >= preis;
    return Card(
      key: const Key('taxi_angebot'),
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ziel.name,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 4),
            Text(
              '${context.strecke(Zustand.zahl(a['meter']).toDouble())} · ${context.geld(preis)}',
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const Key('taxi_bestellen'),
              icon: const Icon(Icons.local_taxi),
              onPressed: reicht ? () => _bestellen(ziel) : null,
              label: Text(
                reicht
                    ? '${context.t('Bestellen')} · ${context.geld(preis)}'
                    : context.t('Bargeld reicht nicht'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bezahlt(BuildContext context, Map<String, dynamic> f) {
    final ziel = Zustand.karte(f['ziel']);
    return Card(
      key: const Key('taxi_bezahlt'),
      margin: const EdgeInsets.all(12),
      color: Neon.gelb.withValues(alpha: 0.15),
      child: ListTile(
        leading: const Icon(Icons.local_taxi, color: Neon.gelb),
        title: Text(
          '${context.t('Bezahlt')}: ${ziel['name'] ?? context.t('Ziel')} · ${context.geld(Zustand.zahl(f['preis']))}',
        ),
        subtitle: Text(
          context.t('Dein Taxi kommt. Im Spiel mit E einsteigen.'),
        ),
      ),
    );
  }
}
