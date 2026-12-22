import 'dart:async';

import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Music: the radio stations of Nivo City, a library to pick tracks from, favourites. Controls
/// the music of the game on the PC, or plays it on this phone ("Auf diesem Handy").
/// The server decides what plays (`musik_stand`); the app only asks for changes.
class MusikApp extends StatefulWidget {
  const MusikApp({super.key});

  @override
  State<MusikApp> createState() => _MusikState();
}

enum _Bereich { radio, mediathek, favoriten }

class _MusikState extends State<MusikApp> {
  _Bereich _bereich = _Bereich.radio;

  /// Station opened in the library, null = list of stations.
  String? _offen;
  Timer? _takt;

  @override
  void initState() {
    super.initState();
    // The progress bar moves by this device's clock between two server messages.
    _takt = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.zustand.musikKatalog.isEmpty) {
        context.nivos.anfragen('musik_katalog_holen');
      }
    });
  }

  @override
  void dispose() {
    _takt?.cancel();
    super.dispose();
  }

  void _aendern(Map<String, Object?> a) =>
      context.nivos.anfragen('musik_aendern', {'aenderung': a});

  void _ausgabe(bool handy) {
    final n = context.nivos;
    n.musik.hier = handy;
    _aendern({'aktion': 'ausgabe', 'ausgabe': handy ? 'handy' : 'pc'});
    // Handing back stops at once; taking over starts with the server's answer.
    if (!handy) n.musik.abgleichen(n.zustand);
  }

  @override
  Widget build(BuildContext context) {
    final z = context.zustand;
    if (z.musik.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.t('Auf diesem Server gibt es kein Radio.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return Column(
      children: [
        _JetztLaeuft(
          z: z,
          hier: context.nivos.musik.hier,
          aendern: _aendern,
          ausgabe: _ausgabe,
        ),
        if (z.fehler.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              z.fehler,
              key: const Key('musik_fehler'),
              style: const TextStyle(color: Neon.pink),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: SegmentedButton<_Bereich>(
            segments: [
              ButtonSegment(
                value: _Bereich.radio,
                label: Text(context.t('Radio')),
              ),
              ButtonSegment(
                value: _Bereich.mediathek,
                label: Text(context.t('Mediathek')),
              ),
              ButtonSegment(
                value: _Bereich.favoriten,
                label: Text(context.t('Favoriten')),
              ),
            ],
            selected: {_bereich},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() {
              _bereich = s.first;
              _offen = null;
            }),
          ),
        ),
        Expanded(child: _liste(context, z)),
      ],
    );
  }

  Widget _liste(BuildContext context, Zustand z) {
    if (z.musikKatalog.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    switch (_bereich) {
      case _Bereich.radio:
        return _Sender(
          z: z,
          waehlen: (id) =>
              _aendern({'aktion': 'sender', 'sender': id, 'modus': 'radio'}),
        );
      case _Bereich.mediathek:
        final offen = _offen;
        if (offen == null) {
          return _Sender(
            z: z,
            mediathek: true,
            waehlen: (id) => setState(() => _offen = id),
          );
        }
        final s = z.musikSender.firstWhere(
          (s) => s['id'] == offen,
          orElse: () => {},
        );
        return _Titelliste(
          z: z,
          sender: offen,
          titel: (s['titel'] as List? ?? const []).map((e) => '$e').toList(),
          kopf: '${s['name'] ?? ''}',
          zurueck: () => setState(() => _offen = null),
          aendern: _aendern,
        );
      case _Bereich.favoriten:
        return _Titelliste(
          z: z,
          sender: 'favoriten',
          titel: z.favoriten,
          kopf: context.t('Lieblingstitel'),
          aendern: _aendern,
        );
    }
  }
}

Color _farbe(Object? hex) {
  final t = '$hex'.replaceFirst('#', '');
  final v = int.tryParse(t, radix: 16);
  return v == null || t.length != 6 ? Neon.violett : Color(0xff000000 | v);
}

/// The station's logo (assets/sender), [ersatz] for stations without one.
Widget _logo(Object? id, double groesse, Widget ersatz) => Image.asset(
  'assets/sender/sender_$id.png',
  key: Key('musik_logo_$id'),
  width: groesse,
  height: groesse,
  errorBuilder: (_, _, _) => ersatz,
);

String _zeit(int ms) {
  final s = ms ~/ 1000;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// The running track with controls, progress and where it plays.
class _JetztLaeuft extends StatelessWidget {
  const _JetztLaeuft({
    required this.z,
    required this.hier,
    required this.aendern,
    required this.ausgabe,
  });
  final Zustand z;
  final bool hier;
  final void Function(Map<String, Object?>) aendern;
  final void Function(bool handy) ausgabe;

  @override
  Widget build(BuildContext context) {
    final m = z.musik;
    final t = Zustand.karte(m['laeuft']);
    final radio = m['modus'] == 'radio';
    // Running but not heard (on foot without headphones): offer to play, which puts them on.
    final spielt = z.musikKlingt;
    final dauer = Zustand.zahl(t['dauer_ms']);
    final pos = z.musikPosition(DateTime.now());
    final sender = z.musikSender.firstWhere(
      (s) => s['id'] == m['sender'],
      orElse: () => {},
    );
    final farbe = _farbe(sender['farbe']);
    final fav = z.favoriten.contains('${t['id']}');
    return Card(
      key: const Key('musik_jetzt'),
      margin: const EdgeInsets.all(12),
      shadowColor: farbe.withValues(alpha: 0.6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: farbe.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${radio ? context.t('Radio') : context.t('Mediathek')} · ${m['sender_name'] ?? ''}'
                  .toUpperCase(),
              style: pixelStil(farbe, groesse: 10),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: _logo(m['sender'], 64, const SizedBox.shrink()),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t['titel'] ?? '–'}',
                        key: const Key('musik_titel'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${t['kuenstler'] ?? ''}',
                        style: const TextStyle(color: Neon.textMatt),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('musik_favorit'),
                  icon: Icon(fav ? Icons.favorite : Icons.favorite_border),
                  color: fav ? Neon.pink : Neon.textMatt,
                  onPressed: t['id'] == null
                      ? null
                      : () => aendern({
                          'aktion': 'favorit',
                          'titel': t['id'],
                          'an': !fav,
                        }),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: dauer > 0 ? (pos / dauer).clamp(0.0, 1.0) : 0,
                minHeight: 6,
                color: farbe,
                backgroundColor: Neon.nacht,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 8),
              child: Row(
                children: [
                  Text(
                    _zeit(pos),
                    style: TextStyle(
                      fontFamily: Schrift.mono,
                      fontSize: 12,
                      color: farbe,
                      shadows: textLeuchten(farbe, 0.5),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    radio ? context.t('LIVE') : _zeit(dauer),
                    style: radio
                        ? pixelStil(farbe, groesse: 10)
                        : const TextStyle(
                            fontFamily: Schrift.mono,
                            fontSize: 12,
                            color: Neon.textMatt,
                          ),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  key: const Key('musik_zurueck'),
                  icon: const Icon(Icons.skip_previous),
                  onPressed: radio
                      ? null
                      : () => aendern({'aktion': 'zurueck'}),
                ),
                IconButton.filled(
                  key: const Key('musik_spielen'),
                  iconSize: 32,
                  icon: Icon(spielt ? Icons.pause : Icons.play_arrow),
                  onPressed: () =>
                      aendern({'aktion': spielt ? 'pause' : 'spielen'}),
                ),
                IconButton(
                  key: const Key('musik_weiter'),
                  icon: const Icon(Icons.skip_next),
                  onPressed: radio ? null : () => aendern({'aktion': 'weiter'}),
                ),
                if (!radio)
                  IconButton(
                    key: const Key('musik_zufall'),
                    icon: const Icon(Icons.shuffle),
                    color: m['zufall'] == true ? farbe : Neon.textMatt,
                    onPressed: () => aendern({
                      'aktion': 'zufall',
                      'an': m['zufall'] != true,
                    }),
                  ),
              ],
            ),
            _Ausgabe(m: m, hier: hier, ausgabe: ausgabe, aendern: aendern),
            if (t['lizenz'] != null)
              Text(
                '${t['lizenz']} · ${t['kuenstler'] ?? ''}',
                style: const TextStyle(fontSize: 10, color: Neon.textMatt),
              ),
          ],
        ),
      ),
    );
  }
}

/// Where it plays (PC or this phone) and how loud.
class _Ausgabe extends StatelessWidget {
  const _Ausgabe({
    required this.m,
    required this.hier,
    required this.ausgabe,
    required this.aendern,
  });
  final Map<String, dynamic> m;
  final bool hier;
  final void Function(bool handy) ausgabe;
  final void Function(Map<String, Object?>) aendern;

  @override
  Widget build(BuildContext context) {
    final handy = m['ausgabe'] == 'handy';
    final woanders = handy && !hier;
    return Column(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ChoiceChip(
              key: const Key('musik_am_pc'),
              avatar: const Icon(Icons.computer, size: 16),
              label: Text(context.t('Am PC')),
              selected: !handy,
              onSelected: (_) => ausgabe(false),
            ),
            ChoiceChip(
              key: const Key('musik_hier'),
              avatar: const Icon(Icons.smartphone, size: 16),
              label: Text(
                woanders
                    ? context.t('Anderes Handy')
                    : context.t('Auf diesem Handy'),
              ),
              selected: handy,
              onSelected: (_) => ausgabe(true),
            ),
          ],
        ),
        Row(
          children: [
            const Icon(Icons.volume_up, size: 18, color: Neon.textMatt),
            Expanded(
              child: _Lautstaerke(
                wert: Zustand.zahl(m['lautstaerke']).clamp(0, 100).toDouble(),
                setzen: (v) => aendern({'aktion': 'lautstaerke', 'wert': v}),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Volume of the music (on the PC and on this phone); sent once the finger lets go.
class _Lautstaerke extends StatefulWidget {
  const _Lautstaerke({required this.wert, required this.setzen});
  final double wert;
  final void Function(int) setzen;

  @override
  State<_Lautstaerke> createState() => _LautstaerkeState();
}

class _LautstaerkeState extends State<_Lautstaerke> {
  double? _ziehen;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 36,
    child: Slider(
      key: const Key('musik_lautstaerke'),
      value: _ziehen ?? widget.wert,
      max: 100,
      divisions: 20,
      onChanged: (v) => setState(() => _ziehen = v),
      onChangeEnd: (v) {
        setState(() => _ziehen = null);
        widget.setzen(v.round());
      },
    ),
  );
}

/// The stations as cards: in the radio they tune in, in the library they open.
class _Sender extends StatelessWidget {
  const _Sender({
    required this.z,
    required this.waehlen,
    this.mediathek = false,
  });
  final Zustand z;
  final void Function(String id) waehlen;
  final bool mediathek;

  @override
  Widget build(BuildContext context) {
    final aktiv = z.musik['modus'] == 'radio' && !mediathek
        ? '${z.musik['sender']}'
        : '';
    return GridView.count(
      crossAxisCount: 2,
      padding: const EdgeInsets.all(12),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.3,
      children: [
        for (final s in z.musikSender)
          _SenderKarte(
            s: s,
            aktiv: s['id'] == aktiv,
            mediathek: mediathek,
            waehlen: () => waehlen('${s['id']}'),
          ),
      ],
    );
  }
}

class _SenderKarte extends StatelessWidget {
  const _SenderKarte({
    required this.s,
    required this.aktiv,
    required this.mediathek,
    required this.waehlen,
  });
  final Map<String, dynamic> s;
  final bool aktiv;
  final bool mediathek;
  final VoidCallback waehlen;

  @override
  Widget build(BuildContext context) {
    final farbe = _farbe(s['farbe']);
    final anzahl = (s['titel'] as List? ?? const []).length;
    return InkWell(
      key: Key('musik_sender_${s['id']}'),
      borderRadius: BorderRadius.circular(14),
      onTap: waehlen,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: farbe.withValues(alpha: aktiv ? 1 : 0.45),
            width: aktiv ? 2 : 1,
          ),
          boxShadow: aktiv
              ? [
                  BoxShadow(
                    color: farbe.withValues(alpha: 0.45),
                    blurRadius: 14,
                  ),
                ]
              : null,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(farbe.withValues(alpha: 0.14), Neon.nebel),
              Neon.nacht,
            ],
          ),
        ),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _logo(
                  s['id'],
                  76,
                  Icon(
                    aktiv ? Icons.graphic_eq : Icons.radio,
                    color: farbe,
                    size: 18,
                  ),
                ),
                const Spacer(),
                Text(
                  mediathek ? '$anzahl ${context.t('Titel')}' : '',
                  style: const TextStyle(
                    fontFamily: Schrift.mono,
                    fontSize: 11,
                    color: Neon.textMatt,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              '${s['name']}',
              style: const TextStyle(fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${s['genre']}',
              style: TextStyle(
                fontFamily: Schrift.mono,
                fontSize: 11,
                color: farbe,
                shadows: textLeuchten(farbe, 0.4),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Tracks of a station or the favourites; a tap plays from there.
class _Titelliste extends StatelessWidget {
  const _Titelliste({
    required this.z,
    required this.sender,
    required this.titel,
    required this.kopf,
    required this.aendern,
    this.zurueck,
  });
  final Zustand z;
  final String sender;
  final List<String> titel;
  final String kopf;
  final void Function(Map<String, Object?>) aendern;
  final VoidCallback? zurueck;

  @override
  Widget build(BuildContext context) {
    final alle = z.musikTitel;
    final laeuft = z.musik['modus'] == 'liste' && z.musik['sender'] == sender
        ? '${z.musik['titel']}'
        : '';
    final fav = z.favoriten.toSet();
    return ListView(
      children: [
        ListTile(
          leading: zurueck == null
              ? const Icon(Icons.favorite, color: Neon.pink)
              : IconButton(
                  key: const Key('musik_zurueck_liste'),
                  icon: const Icon(Icons.arrow_back),
                  onPressed: zurueck,
                ),
          title: Text(kopf),
          trailing: titel.isEmpty
              ? null
              : TextButton.icon(
                  key: const Key('musik_alle'),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(context.t('Abspielen')),
                  onPressed: () => aendern({
                    'aktion': 'sender',
                    'sender': sender,
                    'modus': 'liste',
                  }),
                ),
        ),
        if (titel.isEmpty)
          ListTile(
            title: Text(context.t('Tippe beim laufenden Titel auf das Herz.')),
          ),
        for (final id in titel)
          if (alle[id] != null)
            ListTile(
              key: Key('musik_titel_$id'),
              dense: true,
              selected: id == laeuft,
              leading: Icon(
                id == laeuft ? Icons.graphic_eq : Icons.music_note,
                size: 20,
              ),
              title: Text('${alle[id]!['titel']}'),
              subtitle: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${alle[id]!['kuenstler']}  '),
                    TextSpan(
                      text: _zeit(Zustand.zahl(alle[id]!['dauer_ms'])),
                      style: const TextStyle(fontFamily: Schrift.mono),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: fav.contains(id)
                  ? const Icon(Icons.favorite, size: 16, color: Neon.pink)
                  : null,
              onTap: () =>
                  aendern({'aktion': 'titel', 'titel': id, 'sender': sender}),
            ),
      ],
    );
  }
}
