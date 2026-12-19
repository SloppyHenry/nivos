import 'dart:math';

import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Your apartment from above: walls, door and furniture as the game has them. Tap a piece to
/// sell it (70 % back), change wall and floor. Placing furniture stays in the game (B at home).
class WohnungApp extends StatefulWidget {
  const WohnungApp({super.key});

  @override
  State<WohnungApp> createState() => _WohnungState();
}

class _WohnungState extends State<WohnungApp> {
  String? _gewaehlt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.nivos.anfragen('wohnung_holen', {'besitzer': ''});
    });
  }

  void _aendern(Map<String, Object?> aktion) =>
      context.nivos.anfragen('wohnung_aendern', {'aktion': aktion});

  @override
  Widget build(BuildContext context) {
    final z = context.nivos.zustand;
    final w = z.wohnung;
    if (w.isEmpty) {
      return Center(
        child: Text(
          z.fehler.isNotEmpty ? z.fehler : context.t('Lade Wohnung …'),
        ),
      );
    }
    final moebel = Zustand.liste(w['moebel']);
    final stueck = moebel.where((m) => m['uid'] == _gewaehlt).firstOrNull;
    final flaechen = Zustand.liste(w['oberflaechen']);
    return ListView(
      children: [
        if (z.fehler.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.info_outline, color: Neon.pink),
            title: Text(z.fehler),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (context, box) => GestureDetector(
                key: const Key('grundriss'),
                onTapUp: (d) => setState(
                  () => _gewaehlt = Grundriss.treffer(
                    w,
                    box.biggest,
                    d.localPosition,
                  ),
                ),
                child: CustomPaint(
                  size: box.biggest,
                  painter: Grundriss(w, _gewaehlt),
                ),
              ),
            ),
          ),
        ),
        if (stueck != null)
          Card(
            key: const Key('stueck'),
            margin: const EdgeInsets.symmetric(horizontal: 12),
            child: ListTile(
              title: Text('${stueck['name']}'),
              subtitle: Text(
                '${context.t('Verkauf')}: ${context.geld(Zustand.zahl(stueck['erloes']))}',
              ),
              trailing: FilledButton.tonal(
                key: const Key('stueck_verkaufen'),
                onPressed: () {
                  _aendern({'art': 'entfernen', 'uid': stueck['uid']});
                  setState(() => _gewaehlt = null);
                },
                child: Text(context.t('Verkaufen')),
              ),
            ),
          )
        else
          ListTile(
            dense: true,
            title: Text(
              '${moebel.length} ${context.t('Möbel')} · ${context.t('Tippe eins an')}',
            ),
          ),
        for (final art in ['wand', 'boden'])
          _flaechen(
            context,
            art,
            '${w['${art}_name'] ?? w[art]}',
            '${w[art]}',
            flaechen,
          ),
      ],
    );
  }

  Widget _flaechen(
    BuildContext context,
    String art,
    String jetzt,
    String id,
    List<Map<String, dynamic>> alle,
  ) {
    final wahl = alle.where((o) => o['art'] == art).toList();
    return ExpansionTile(
      key: Key('flaechen_$art'),
      title: Text(art == 'wand' ? context.t('Wand') : context.t('Boden')),
      subtitle: Text(jetzt),
      children: [
        for (final o in wahl)
          ListTile(
            key: Key('flaeche_${o['id']}'),
            dense: true,
            title: Text('${o['name']}'),
            trailing: o['id'] == id
                ? const Icon(Icons.check, color: Neon.gruen)
                : Text(context.geld(Zustand.zahl(o['preis']))),
            onTap: o['id'] == id
                ? null
                : () =>
                      _aendern({'art': 'oberflaeche', 'oberflaeche': o['id']}),
          ),
      ],
    );
  }
}

/// The floor plan: room rectangle centred at 0/0 (x across, z down), walls and pieces as
/// rotated rectangles of their footprint.
class Grundriss extends CustomPainter {
  Grundriss(this.w, this.gewaehlt);
  final Map<String, dynamic> w;
  final String? gewaehlt;

  static double _d(Object? v) => (v as num?)?.toDouble() ?? 0;

  static (double, Offset) _mass(Map<String, dynamic> w, Size s) {
    final r = Zustand.karte(w['raum']);
    final b = max(_d(r['breite']), 1.0), t = max(_d(r['tiefe']), 1.0);
    final m = min(s.width / (b + 1), s.height / (t + 1));
    return (m, Offset(s.width / 2, s.height / 2));
  }

  static Offset _p(double m, Offset mitte, double x, double z) =>
      mitte + Offset(x * m, z * m);

  /// The piece under [at] (smallest first), null for none.
  static String? treffer(Map<String, dynamic> w, Size s, Offset at) {
    final (m, mitte) = _mass(w, s);
    final teile = Zustand.liste(w['moebel'])
      ..sort(
        (a, b) => (_d(a['breite']) * _d(a['tiefe'])).compareTo(
          _d(b['breite']) * _d(b['tiefe']),
        ),
      );
    for (final t in teile) {
      final c = _p(m, mitte, _d(t['x']), _d(t['z']));
      final halb = max(_d(t['breite']), _d(t['tiefe'])) * m / 2 + 4;
      if ((at - c).distance <= max(halb, 12)) return '${t['uid']}';
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size s) {
    final (m, mitte) = _mass(w, s);
    final r = Zustand.karte(w['raum']);
    final b = _d(r['breite']), t = _d(r['tiefe']);
    final raum = Rect.fromCenter(center: mitte, width: b * m, height: t * m);
    canvas.drawRRect(
      RRect.fromRectAndRadius(raum, const Radius.circular(4)),
      Paint()..color = Neon.cyan.withValues(alpha: 0.06),
    );
    final linie = Paint()
      ..color = Neon.cyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(raum, linie);
    // Door gap.
    final tuer = _p(m, mitte, _d(r['tuer_x']), _d(r['tuer_z']));
    canvas.drawCircle(
      tuer,
      0.45 * m,
      Paint()..color = Neon.gelb.withValues(alpha: 0.35),
    );
    for (final wd in Zustand.liste(w['waende'])) {
      canvas.drawLine(
        _p(m, mitte, _d(wd['x0']), _d(wd['z0'])),
        _p(m, mitte, _d(wd['x1']), _d(wd['z1'])),
        linie..strokeWidth = wd['art'] == 'halb' ? 1.5 : 3,
      );
    }
    for (final st in Zustand.liste(w['moebel'])) {
      final an = st['uid'] == gewaehlt;
      final farbe = st['montage'] == 'wand'
          ? Neon.gelb
          : st['montage'] == 'teppich'
          ? Neon.textMatt
          : Neon.pink;
      canvas.save();
      canvas.translate(mitte.dx + _d(st['x']) * m, mitte.dy + _d(st['z']) * m);
      canvas.rotate(-_d(st['rot']) * pi / 2);
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: max(_d(st['breite']), 0.2) * m,
        height: max(_d(st['tiefe']), 0.2) * m,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        Paint()..color = farbe.withValues(alpha: an ? 0.75 : 0.3),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        Paint()
          ..color = an ? Colors.white : farbe
          ..style = PaintingStyle.stroke
          ..strokeWidth = an ? 2 : 1,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(Grundriss alt) => alt.w != w || alt.gewaehlt != gewaehlt;
}
