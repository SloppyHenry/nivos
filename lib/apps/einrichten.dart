import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';
import 'einrichten_plan.dart';
import 'einrichten_teile.dart';
import 'einrichten_besuch.dart';
import 'einrichten_sammlung.dart';
import 'einrichten_stimmung.dart';
import 'einrichten_vorlagen.dart';
import 'einrichten_wert.dart';
import 'moebel_bild.dart';

/// "Einrichten": the own apartment from above. Pieces from the furniture storage are dragged
/// onto the grid, pieces in the room are moved, turned, stored or sold, and wall and floor
/// change. Every spot is checked by the game first (`wohnung_pruefen`, the same Rust check
/// as the editor on the PC): green can be placed, red shows the reason. Changes reach the
/// game live for everyone in the room.
class EinrichtenApp extends StatefulWidget {
  const EinrichtenApp({super.key});

  @override
  State<EinrichtenApp> createState() => _EinrichtenState();
}

class _EinrichtenState extends State<EinrichtenApp> {
  String? _gewaehlt;

  /// The piece being placed (`teil`) or moved (`uid`): `{x, z, rot, breite, tiefe, …}`.
  Map<String, dynamic> _geist = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final n = context.nivos;
      _holen();
      n.anfragen('wohnungen_holen');
      n.anfragen('moebel_katalog_holen');
      n.anfragen('musik_katalog_holen');
    });
  }

  String get _adresse => context.zustand.einrichtung.adresse;

  void _holen() => context.nivos.anfragen('wohnung_holen', {
    'besitzer': '',
    'adresse': _adresse,
  });

  void _aendern(Map<String, Object?> aktion) => context.nivos.anfragen(
    'wohnung_aendern',
    {'aktion': aktion, 'adresse': _adresse},
  );

  /// Switches a lamp, TV or radio of the home (works from anywhere for the owner).
  void _nutzen(String uid, {String sender = ''}) =>
      context.nivos.anfragen('moebel_nutzen', {
        'besitzer': '',
        'uid': uid,
        'adresse': _adresse,
        if (sender.isNotEmpty) 'sender': sender,
      });

  /// Switches to another own home and loads it.
  void _wechseln(String adresse) {
    final z = context.zustand;
    if (adresse == z.einrichtung.adresse) return;
    setState(() {
      z.einrichtung.adresse = adresse;
      z.wohnung = {};
      _gewaehlt = null;
      _geist = {};
    });
    _holen();
  }

  /// The action the ghost stands for: placing a stored piece or moving a placed one.
  Map<String, Object?> _aktion() => {
    if (_geist['uid'] != null) ...{'art': 'bewegen', 'uid': _geist['uid']},
    if (_geist['uid'] == null) ...{'art': 'setzen', 'teil': _geist['teil']},
    'x': _geist['x'],
    'z': _geist['z'],
    'rot': _geist['rot'],
    'farbe': _geist['farbe'] ?? 'standard',
    // Wall pieces go to the nearest wall, small pieces onto the carrier under them.
    'ort': 'auto',
  };

  /// Puts the ghost at a new spot and asks the game whether it fits there.
  void _geistAn(Map<String, dynamic> neu) {
    setState(() => _geist = neu);
    context.zustand.einrichtung.pruefung = {};
    context.nivos.anfragen('wohnung_pruefen', {
      'aktion': _aktion(),
      'adresse': _adresse,
    });
  }

  bool? _ok() {
    final p = context.zustand.einrichtung.pruefung;
    if (p.isEmpty) return null;
    return '${p['fehler']}'.isEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final z = context.zustand;
    final w = z.wohnung;
    if (w.isEmpty && z.einrichtung.adresse.isEmpty) {
      return Center(
        child: Text(
          z.fehler.isNotEmpty ? z.fehler : context.t('Lade Wohnung …'),
        ),
      );
    }
    final moebel = Zustand.liste(w['moebel']);
    final stueck = moebel.where((m) => m['uid'] == _gewaehlt).firstOrNull;
    return ListView(
      children: [
        WohnungWahl(
          wohnungen: z.einrichtung.wohnungen,
          adresse: z.einrichtung.adresse,
          waehlen: _wechseln,
        ),
        WohnwertKarte(wert: Zustand.karte(w['wohnwert'])),
        if (_adresse.isEmpty) BesuchKarte(recht: '${w['besuch'] ?? ''}'),
        VorlagenKarte(w: w, aendern: _aendern),
        StimmungKarte(w: w, aendern: _aendern),
        SammlungKarte(w: w, aendern: _aendern),
        if (z.fehler.isNotEmpty)
          ListTile(
            dense: true,
            leading: const Icon(Icons.info_outline, color: Neon.pink),
            title: Text(z.fehler),
          ),
        if (w.isEmpty)
          ListTile(title: Text(context.t('Lade Wohnung …')))
        else
          Padding(
            padding: const EdgeInsets.all(12),
            child: AspectRatio(aspectRatio: 1, child: _plan(w)),
          ),
        if (_geist.isNotEmpty)
          GeistLeiste(
            geist: _geist,
            ok: _ok(),
            grund: '${z.einrichtung.pruefung['fehler'] ?? ''}',
            kosten: Zustand.zahl(z.einrichtung.pruefung['kosten']),
            drehen: () => _geistAn({
              ..._geist,
              'rot': (Zustand.zahl(_geist['rot']) + 1) % 4,
            }),
            abbrechen: () => setState(() => _geist = {}),
            setzen: () {
              _aendern(_aktion());
              setState(() => _geist = {});
            },
          )
        else if (stueck != null)
          StueckLeiste(
            stueck: stueck,
            verschieben: () => _geistAn({...stueck}),
            drehen: () => _aendern({
              'art': 'bewegen',
              'uid': stueck['uid'],
              'x': stueck['x'],
              'z': stueck['z'],
              'rot': (Zustand.zahl(stueck['rot']) + 1) % 4,
              'farbe': stueck['farbe'] ?? 'standard',
            }),
            einlagern: () {
              _aendern({'art': 'einlagern', 'uid': stueck['uid']});
              setState(() => _gewaehlt = null);
            },
            verkaufen: () {
              _aendern({'art': 'entfernen', 'uid': stueck['uid']});
              setState(() => _gewaehlt = null);
            },
            an: (w['an'] as List? ?? const []).contains(stueck['uid']),
            schalten:
                const [
                  'lampe',
                  'radio',
                  'fernseher',
                ].contains(stueck['nutzung'])
                ? () => _nutzen('${stueck['uid']}')
                : null,
          )
        else
          ListTile(
            dense: true,
            title: Text(
              '${moebel.length} ${context.t('Möbel')} · '
              '${context.t('Tippe eins an oder zieh eins aus dem Lager')}',
            ),
          ),
        if (moebel.any((m) => m['nutzung'] == 'radio'))
          SenderWahl(
            sender: z.musikSender,
            aktuell: '${w['sender'] ?? ''}',
            waehlen: (id) => _nutzen('', sender: id),
          ),
        LagerLeiste(
          lager: z.einrichtung.lager,
          nehmen: (p) => _geistAn({
            'teil': p['teil'],
            'farbe': p['farbe'],
            'x': 0.0,
            'z': 0.0,
            'rot': 0,
            'breite': p['breite'],
            'tiefe': p['tiefe'],
          }),
          zumShop: () => context.nivos.appOeffnen('shop'),
        ),
        for (final art in ['wand', 'boden'])
          FlaechenWahl(art: art, w: w, aendern: _aendern),
      ],
    );
  }

  Widget _plan(Map<String, dynamic> w) => LayoutBuilder(
    builder: (context, box) => DragTarget<Map<String, dynamic>>(
      onAcceptWithDetails: (d) {
        final lokal = (context.findRenderObject() as RenderBox).globalToLocal(
          d.offset,
        );
        final (x, z) = Grundriss.ort(
          w,
          box.biggest,
          lokal + const Offset(28, 28),
        );
        final p = d.data;
        _geistAn({
          'teil': p['teil'],
          'farbe': p['farbe'],
          'x': x,
          'z': z,
          'rot': 0,
          'breite': p['breite'],
          'tiefe': p['tiefe'],
        });
      },
      builder: (context, _, _) => GestureDetector(
        key: const Key('grundriss'),
        onTapUp: (d) {
          if (_geist.isNotEmpty) {
            final (x, z) = Grundriss.ort(w, box.biggest, d.localPosition);
            _geistAn({..._geist, 'x': x, 'z': z});
            return;
          }
          setState(
            () =>
                _gewaehlt = Grundriss.treffer(w, box.biggest, d.localPosition),
          );
        },
        onPanEnd: _geist.isEmpty ? null : (_) => _geistAn(_geist),
        onPanUpdate: _geist.isEmpty
            ? null
            : (d) {
                final (x, z) = Grundriss.ort(w, box.biggest, d.localPosition);
                setState(() => _geist = {..._geist, 'x': x, 'z': z});
              },
        child: CustomPaint(
          size: box.biggest,
          painter: Grundriss(w, _gewaehlt, geist: _geist, ok: _ok()),
        ),
      ),
    ),
  );
}

/// Bottom row of the storage: pieces to drag onto the plan (or tap to put them in the middle).
/// Wall pieces go to the wall nearest to where they are put. Empty: a way to the shop.
class LagerLeiste extends StatelessWidget {
  const LagerLeiste({
    super.key,
    required this.lager,
    required this.nehmen,
    required this.zumShop,
  });

  final List<Map<String, dynamic>> lager;
  final void Function(Map<String, dynamic>) nehmen;
  final VoidCallback zumShop;

  @override
  Widget build(BuildContext context) {
    if (lager.isEmpty) {
      return ListTile(
        key: const Key('lager_leer'),
        leading: const Icon(Icons.inventory_2_outlined, color: Neon.textMatt),
        title: Text(context.t('Dein Möbellager ist leer.')),
        trailing: FilledButton.tonal(
          key: const Key('zum_shop'),
          onPressed: zumShop,
          child: Text(context.t('Zum Nivo Shop')),
        ),
      );
    }
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [for (final p in lager) _teil(context, p)],
      ),
    );
  }

  Widget _teil(BuildContext context, Map<String, dynamic> p) {
    final wand = p['montage'] == 'wand';
    final bild = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MoebelBild(
          '${p['teil']}',
          groesse: 56,
          rand: wand ? Neon.dunst : Neon.cyan,
        ),
        Text(
          '×${Zustand.zahl(p['anzahl'])}',
          style: const TextStyle(fontSize: 11),
        ),
      ],
    );
    final inhalt = Padding(padding: const EdgeInsets.all(4), child: bild);
    return Draggable<Map<String, dynamic>>(
      key: Key('lager_${p['teil']}'),
      data: p,
      feedback: Material(
        color: Colors.transparent,
        child: MoebelBild('${p['teil']}'),
      ),
      childWhenDragging: Opacity(opacity: 0.4, child: inhalt),
      child: GestureDetector(onTap: () => nehmen(p), child: inhalt),
    );
  }
}
