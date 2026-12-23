import 'package:flutter/material.dart';

import '../kern/nivos.dart';
import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';
import 'eauto.dart' show Sekundentakt;
import 'kino_teile.dart';

/// Names of the halls by their id in the building model.
const saalNamen = {
  'saal_1_max': 'Saal 1 · Max',
  'saal_2_normal': 'Saal 2',
  'saal_3_paerchen': 'Saal 3 · Pärchen',
  'saal_4_luxus': 'Saal 4 · Luxus',
  'saal_5_liege': 'Saal 5 · Liegen',
  'autokino': 'Autokino',
};

/// Minutes and seconds, with hours for long films.
String filmZeit(int ms) {
  final s = ms ~/ 1000;
  final mm = '${s ~/ 60 % 60}', ss = '${s % 60}'.padLeft(2, '0');
  return s < 3600 ? '$mm:$ss' : '${s ~/ 3600}:${mm.padLeft(2, '0')}:$ss';
}

/// Remote control of the cinema hall the character sits in: share a YouTube video, play, pause,
/// jump, order the playlist. The server keeps the state; the film runs in the game only.
class KinoApp extends StatefulWidget {
  const KinoApp({super.key});

  @override
  State<KinoApp> createState() => _KinoState();
}

class _KinoState extends State<KinoApp> with Sekundentakt {
  final _link = TextEditingController();
  bool _keinLink = false;

  /// Position (ms) while the slider is being dragged.
  double? _zieht;

  @override
  void beimOeffnen() => context.nivos.leiseAnfragen('kino_holen');

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _aendern(String aktion, [Map<String, Object?> mehr = const {}]) =>
      kinoAendern(context.nivos, aktion, mehr);

  void _einfuegen() {
    final gut = context.nivos.teilen(_link.text);
    setState(() => _keinLink = !gut);
    if (gut) _link.clear();
  }

  void _teilen(Nivos n, {required bool jetzt}) {
    final v = n.geteilt!;
    _aendern('teilen', {'link': v.link, 'titel': v.titel, 'jetzt': jetzt});
    n.geteiltWeg();
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final nein = z.fehlerZu['kino_holen'];
    if (nein != null) return Center(child: Text(context.t(nein)));
    final drin = z.imKino;
    final darf = drin && z.kino['darf_steuern'] == true;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (z.fehler.isNotEmpty)
          ListTile(
            key: const Key('kino_fehler'),
            leading: const Icon(Icons.info_outline, color: Neon.pink),
            title: Text(context.t(z.fehler)),
          ),
        if (!drin)
          ListTile(
            key: const Key('kino_draussen'),
            leading: const Icon(Icons.event_seat, color: Neon.gelb),
            title: Text(context.t('kino_hilfe')),
          )
        else
          Text(
            context.t(saalNamen[z.kino['saal']] ?? '${z.kino['saal']}'),
            key: const Key('kino_saal'),
            style: pixelStil(Neon.gelb, groesse: 16),
          ),
        if (n.geteilt != null) _geteilt(context, n, darf),
        if (drin) _film(context, z, darf),
        _einfuegenFeld(context),
        if (drin) ...[
          if (!darf)
            ListTile(title: Text(context.t('Nur der Gastgeber steuert.'))),
          KinoListe(darf: darf),
          const KinoLeute(),
        ],
      ],
    );
  }

  Widget _geteilt(BuildContext context, Nivos n, bool darf) {
    final v = n.geteilt!;
    return Card(
      key: const Key('kino_geteilt'),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.t('Geteiltes Video')),
            Text(
              v.titel.isEmpty ? v.link : v.titel,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                FilledButton(
                  key: const Key('kino_jetzt'),
                  onPressed: darf ? () => _teilen(n, jetzt: true) : null,
                  child: Text(context.t('Jetzt zeigen')),
                ),
                FilledButton.tonal(
                  key: const Key('kino_anhaengen'),
                  onPressed: darf ? () => _teilen(n, jetzt: false) : null,
                  child: Text(context.t('An die Playlist')),
                ),
                TextButton(
                  key: const Key('kino_verwerfen'),
                  onPressed: n.geteiltWeg,
                  child: Text(context.t('Verwerfen')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _einfuegenFeld(BuildContext context) => TextField(
    key: const Key('kino_link'),
    controller: _link,
    keyboardType: TextInputType.url,
    onSubmitted: (_) => _einfuegen(),
    decoration: InputDecoration(
      labelText: context.t('YouTube-Link einfügen'),
      errorText: _keinLink ? context.t('Das ist kein YouTube-Link.') : null,
      suffixIcon: IconButton(
        key: const Key('kino_einfuegen'),
        icon: const Icon(Icons.arrow_forward),
        onPressed: _einfuegen,
      ),
    ),
  );

  Widget _film(BuildContext context, Zustand z, bool darf) {
    final film = Zustand.karte(z.kino['film']);
    if (film.isEmpty) {
      return ListTile(
        title: Text(context.t('Es läuft kein Film.')),
        subtitle: Text(
          context.t(
            'Teile ein Video aus der YouTube-App oder füge einen Link ein.',
          ),
        ),
      );
    }
    final dauer = Zustand.zahl(film['dauer_ms']);
    final jetzt = _zieht?.round() ?? z.kinoPosition(context.nivos.jetzt());
    return Card(
      key: const Key('kino_film'),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              filmTitel(film),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            Text('${context.t('von')} ${film['von']}'),
            if (dauer > 0)
              Slider(
                key: const Key('kino_stelle'),
                max: dauer.toDouble(),
                value: jetzt.clamp(0, dauer).toDouble(),
                onChanged: darf ? (v) => setState(() => _zieht = v) : null,
                onChangeEnd: (v) {
                  setState(() => _zieht = null);
                  _aendern('springen', {'position_ms': v.round()});
                },
              ),
            Text(
              dauer > 0
                  ? '${filmZeit(jetzt)} / ${filmZeit(dauer)}'
                  : filmZeit(jetzt),
              key: const Key('kino_zeit'),
              textAlign: TextAlign.center,
            ),
            _knoepfe(z, darf, jetzt),
          ],
        ),
      ),
    );
  }

  Widget _knoepfe(Zustand z, bool darf, int jetzt) {
    final laeuft = z.kino['laeuft'] == true;
    Widget knopf(
      String key,
      IconData icon,
      VoidCallback los, [
      double g = 28,
    ]) => IconButton(
      key: Key(key),
      iconSize: g,
      icon: Icon(icon),
      onPressed: darf ? los : null,
    );
    void springen(int um) =>
        _aendern('springen', {'position_ms': jetzt + um < 0 ? 0 : jetzt + um});
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        knopf('kino_zurueck', Icons.replay_10, () => springen(-10000)),
        knopf(
          'kino_spielen',
          laeuft ? Icons.pause_circle : Icons.play_circle,
          () => _aendern(laeuft ? 'pause' : 'spielen'),
          48,
        ),
        knopf('kino_vor', Icons.forward_10, () => springen(10000)),
        knopf('kino_weiter', Icons.skip_next, () => _aendern('weiter')),
      ],
    );
  }
}
