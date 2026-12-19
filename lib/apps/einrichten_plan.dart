import 'dart:math';

import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';

/// The floor plan of the furnishing app: room rectangle centred at 0/0 (x across, z down),
/// door, walls and pieces as rotated rectangles of their footprint, the selected piece lit,
/// and the piece being placed or moved (`geist`) green when the game accepts the spot and red
/// when it refuses it. Only drawing and converting points; the game checks every spot.
class Grundriss extends CustomPainter {
  Grundriss(this.w, this.gewaehlt, {this.geist = const {}, this.ok});
  final Map<String, dynamic> w;
  final String? gewaehlt;

  /// `{x, z, rot, breite, tiefe, uid?}` of the piece being placed or moved; empty for none.
  final Map<String, dynamic> geist;

  /// Answer of the game for [geist]: true fine, false refused, null not known yet.
  final bool? ok;

  /// Grid of the placing in metres (the game's editor snaps to the same quarter metre).
  static const raster = 0.25;

  static double d(Object? v) => (v as num?)?.toDouble() ?? 0;

  /// Pixels per metre and the screen point of the room centre.
  static (double, Offset) mass(Map<String, dynamic> w, Size s) {
    final r = Zustand.karte(w['raum']);
    final b = max(d(r['breite']), 1.0), t = max(d(r['tiefe']), 1.0);
    final m = min(s.width / (b + 1), s.height / (t + 1));
    return (m, Offset(s.width / 2, s.height / 2));
  }

  static Offset _p(double m, Offset mitte, double x, double z) =>
      mitte + Offset(x * m, z * m);

  /// Room point (x, z) under the screen point [at], snapped to [raster].
  static (double, double) ort(Map<String, dynamic> w, Size s, Offset at) {
    final (m, mitte) = mass(w, s);
    double r(double v) => (v / raster).roundToDouble() * raster;
    return (r((at.dx - mitte.dx) / m), r((at.dy - mitte.dy) / m));
  }

  /// The piece under [at] (smallest first), null for none.
  static String? treffer(Map<String, dynamic> w, Size s, Offset at) {
    final (m, mitte) = mass(w, s);
    final teile = Zustand.liste(w['moebel'])
      ..sort(
        (a, b) => (d(a['breite']) * d(a['tiefe'])).compareTo(
          d(b['breite']) * d(b['tiefe']),
        ),
      );
    for (final t in teile) {
      final c = _p(m, mitte, d(t['x']), d(t['z']));
      final halb = max(d(t['breite']), d(t['tiefe'])) * m / 2 + 4;
      if ((at - c).distance <= max(halb, 12)) return '${t['uid']}';
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size s) {
    final (m, mitte) = mass(w, s);
    final r = Zustand.karte(w['raum']);
    final raum = Rect.fromCenter(
      center: mitte,
      width: d(r['breite']) * m,
      height: d(r['tiefe']) * m,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(raum, const Radius.circular(4)),
      Paint()..color = Neon.cyan.withValues(alpha: 0.06),
    );
    _raster(canvas, raum, m);
    final linie = Paint()
      ..color = Neon.cyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(raum, linie);
    final tuer = _p(m, mitte, d(r['tuer_x']), d(r['tuer_z']));
    canvas.drawCircle(
      tuer,
      0.45 * m,
      Paint()..color = Neon.gelb.withValues(alpha: 0.35),
    );
    for (final wd in Zustand.liste(w['waende'])) {
      canvas.drawLine(
        _p(m, mitte, d(wd['x0']), d(wd['z0'])),
        _p(m, mitte, d(wd['x1']), d(wd['z1'])),
        linie..strokeWidth = wd['art'] == 'halb' ? 1.5 : 3,
      );
    }
    for (final st in Zustand.liste(w['moebel'])) {
      if (geist.isNotEmpty && st['uid'] == geist['uid']) continue;
      final farbe = st['montage'] == 'wand'
          ? Neon.gelb
          : st['montage'] == 'teppich'
          ? Neon.textMatt
          : Neon.pink;
      _stueck(canvas, m, mitte, st, farbe, st['uid'] == gewaehlt);
    }
    if (geist.isNotEmpty) {
      final farbe = ok == null ? Neon.mond : (ok! ? Neon.gruen : Neon.pink);
      _stueck(canvas, m, mitte, geist, farbe, true);
    }
  }

  void _raster(Canvas canvas, Rect raum, double m) {
    final p = Paint()
      ..color = Neon.cyan.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var x = raum.left + m; x < raum.right; x += m) {
      canvas.drawLine(Offset(x, raum.top), Offset(x, raum.bottom), p);
    }
    for (var y = raum.top + m; y < raum.bottom; y += m) {
      canvas.drawLine(Offset(raum.left, y), Offset(raum.right, y), p);
    }
  }

  void _stueck(
    Canvas canvas,
    double m,
    Offset mitte,
    Map<String, dynamic> st,
    Color farbe,
    bool an,
  ) {
    canvas.save();
    canvas.translate(mitte.dx + d(st['x']) * m, mitte.dy + d(st['z']) * m);
    canvas.rotate(-d(st['rot']) * pi / 2);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: max(d(st['breite']), 0.2) * m,
      height: max(d(st['tiefe']), 0.2) * m,
    );
    final form = RRect.fromRectAndRadius(rect, const Radius.circular(3));
    canvas.drawRRect(
      form,
      Paint()..color = farbe.withValues(alpha: an ? 0.7 : 0.3),
    );
    canvas.drawRRect(
      form,
      Paint()
        ..color = an ? Colors.white : farbe
        ..style = PaintingStyle.stroke
        ..strokeWidth = an ? 2 : 1,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(Grundriss alt) =>
      alt.w != w ||
      alt.gewaehlt != gewaehlt ||
      alt.geist != geist ||
      alt.ok != ok;
}
