import 'dart:math';

import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';

/// A point of the world: x east, y up, z south (as in the game).
typedef P3 = ({double x, double y, double z});

/// The orbit camera of the 3D map: looks at [ziel] from [abstand] metres, turned by [drehung]
/// around the vertical and tilted [neigung] above the ground.
class Kamera {
  Kamera({
    this.zielX = 0,
    this.zielZ = 0,
    this.abstand = 600,
    this.drehung = 0,
    this.neigung = 0.75,
  });
  double zielX;
  double zielZ;
  double abstand;
  double drehung;
  double neigung;

  static const minNeigung = 0.25;
  static const maxNeigung = pi / 2 - 0.02;
  static const minAbstand = 40.0;
  static const maxAbstand = 6000.0;
  static const sichtwinkel = 50 * pi / 180;
  static const nah = 1.0;

  P3 get auge => (
    x: zielX + abstand * cos(neigung) * sin(drehung),
    y: abstand * sin(neigung),
    z: zielZ + abstand * cos(neigung) * cos(drehung),
  );

  void drehen(double winkel) => drehung += winkel;

  void neigen(double d) =>
      neigung = (neigung + d).clamp(minNeigung, maxNeigung).toDouble();

  void zoomen(double faktor) =>
      abstand = (abstand / faktor).clamp(minAbstand, maxAbstand).toDouble();

  /// Moves the target by a screen drag of [dx], [dy] pixels on a view [hoehe] pixels high.
  void schieben(double dx, double dy, double hoehe) {
    final m = abstand * 2 * tan(sichtwinkel / 2) / max(hoehe, 1);
    // Screen right and screen up projected onto the ground.
    final rx = cos(drehung), rz = -sin(drehung);
    final vx = -sin(drehung), vz = -cos(drehung);
    zielX -= (dx * rx - dy * vx) * m;
    zielZ -= (dx * rz - dy * vz) * m;
  }

  /// The view for a canvas of [groesse].
  Blick blick(Size groesse) => Blick(this, groesse);
}

/// Projection of one frame.
class Blick {
  Blick(Kamera k, this.groesse) : auge = k.auge {
    final fx = k.zielX - auge.x, fy = -auge.y, fz = k.zielZ - auge.z;
    final fl = sqrt(fx * fx + fy * fy + fz * fz);
    vorn = (x: fx / fl, y: fy / fl, z: fz / fl);
    // right = forward × up
    final rx = -vorn.z, rz = vorn.x;
    final rl = sqrt(rx * rx + rz * rz);
    rechts = (x: rx / rl, y: 0.0, z: rz / rl);
    // up = right × forward
    oben = (
      x: rechts.y * vorn.z - rechts.z * vorn.y,
      y: rechts.z * vorn.x - rechts.x * vorn.z,
      z: rechts.x * vorn.y - rechts.y * vorn.x,
    );
    brennweite = groesse.height / (2 * tan(Kamera.sichtwinkel / 2));
  }
  final Size groesse;
  final P3 auge;
  late final P3 vorn;
  late final P3 rechts;
  late final P3 oben;
  late final double brennweite;

  /// Camera space: (right, up, depth).
  P3 kamera(P3 p) {
    final vx = p.x - auge.x, vy = p.y - auge.y, vz = p.z - auge.z;
    return (
      x: vx * rechts.x + vy * rechts.y + vz * rechts.z,
      y: vx * oben.x + vy * oben.y + vz * oben.z,
      z: vx * vorn.x + vy * vorn.y + vz * vorn.z,
    );
  }

  Offset bild(P3 c) => Offset(
    groesse.width / 2 + c.x / c.z * brennweite,
    groesse.height / 2 - c.y / c.z * brennweite,
  );

  /// Screen point of world point [p], null behind the camera.
  Offset? punkt(P3 p) {
    final c = kamera(p);
    return c.z < Kamera.nah ? null : bild(c);
  }

  /// Where the ray through screen point [o] meets the ground, null above the horizon.
  ({double x, double z})? boden(Offset o) {
    final sx = (o.dx - groesse.width / 2) / brennweite;
    final sy = -(o.dy - groesse.height / 2) / brennweite;
    final dx = vorn.x + rechts.x * sx + oben.x * sy;
    final dy = vorn.y + rechts.y * sx + oben.y * sy;
    final dz = vorn.z + rechts.z * sx + oben.z * sy;
    if (dy >= -1e-6) return null;
    final t = -auge.y / dy;
    return (x: auge.x + dx * t, z: auge.z + dz * t);
  }

  /// A polyline at height [y], cut at the near plane, as screen paths.
  Path linie(List<Offset> punkte, double y) {
    final pfad = Path();
    P3? vor;
    var offen = false;
    for (final q in punkte) {
      final c = kamera((x: q.dx, y: y, z: q.dy));
      if (vor != null) {
        var a = vor, b = c;
        if (a.z < Kamera.nah && b.z < Kamera.nah) {
          offen = false;
        } else {
          if (a.z < Kamera.nah) a = _schnitt(b, a);
          if (b.z < Kamera.nah) b = _schnitt(a, b);
          final pa = bild(a), pb = bild(b);
          if (!offen) pfad.moveTo(pa.dx, pa.dy);
          pfad.lineTo(pb.dx, pb.dy);
          offen = c.z >= Kamera.nah;
        }
      }
      vor = c;
    }
    return pfad;
  }

  static P3 _schnitt(P3 innen, P3 aussen) {
    final t = (innen.z - Kamera.nah) / (innen.z - aussen.z);
    return (
      x: innen.x + (aussen.x - innen.x) * t,
      y: innen.y + (aussen.y - innen.y) * t,
      z: Kamera.nah,
    );
  }
}

/// Everything the 3D map draws, prepared once per plan.
class KartenDaten {
  KartenDaten(
    Map<String, dynamic> plan, [
    Iterable<Map<String, dynamic>>? haeuser,
  ]) : strassen = [
         for (final s in Zustand.liste(plan['strassen']))
           (
             k: Zustand.zahl(s['k']),
             p: [
               for (final q in s['p'] as List? ?? const [])
                 Offset((q[0] as num).toDouble(), (q[1] as num).toDouble()),
             ],
           ),
       ],
       haeuser = [
         for (final g in haeuser ?? Zustand.liste(plan['gebaeude']))
           (
             h: Zustand.zahl(g['h']).toDouble(),
             p: [
               for (final q in g['p'] as List? ?? const [])
                 Offset((q[0] as num).toDouble(), (q[1] as num).toDouble()),
             ],
           ),
       ],
       saeulen = [
         for (final s in Zustand.liste(plan['saeulen']))
           Offset(
             (s['x'] as num? ?? 0).toDouble(),
             (s['z'] as num? ?? 0).toDouble(),
           ),
       ];
  final List<({int k, List<Offset> p})> strassen;
  final List<({double h, List<Offset> p})> haeuser;
  final List<Offset> saeulen;
}

/// Draws the city in 3D: ground, roads, extruded buildings (back to front), the route as a
/// glowing band, stations as pillars, the car and the player.
class Karte3dMaler extends CustomPainter {
  Karte3dMaler({
    required this.daten,
    required this.kamera,
    required this.route,
    required this.ich,
    required this.auto,
    required this.version,
    this.autoYaw,
    this.laeden = const [],
  });
  final KartenDaten daten;
  final Kamera kamera;
  final List<Offset> route;
  final Offset? ich;
  final Offset? auto;

  /// Facing of the parked car (radians, as the game's yaw); null draws no heading.
  final double? autoYaw;

  /// Shops and vending machines; open ones glow.
  final List<({Offset p, bool offen})> laeden;

  /// Changes whenever the camera moved (the camera object stays the same).
  final int version;

  /// Buildings farther than this from the camera target are never drawn (m).
  static const sichtweite = 2500.0;

  @override
  void paint(Canvas canvas, Size size) {
    final b = kamera.blick(size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Neon.nebel, Neon.nacht],
        ).createShader(Offset.zero & size),
    );
    final strich = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final s in daten.strassen) {
      final schnell = s.k == 9 || s.k == 10;
      // Lanes, foot, gravel and forest paths: thin and faint, for orientation only.
      final weg = s.k >= 5 && s.k <= 8;
      strich
        ..color = schnell
            ? Neon.violett
            : weg
            ? Neon.dunst.withValues(alpha: 0.45)
            : Neon.dunst
        ..strokeWidth = schnell
            ? 2.5
            : weg
            ? 0.8
            : 1.6;
      canvas.drawPath(b.linie(s.p, 0), strich);
    }
    _haeuser(canvas, b);
    // Route and markers stay visible in front of the buildings.
    if (route.length >= 2) {
      canvas.drawPath(
        b.linie(route, 0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Neon.pink
          ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3),
      );
    }
    for (final s in daten.saeulen) {
      _saeule(canvas, b, s);
    }
    for (final l in laeden) {
      _laden(canvas, b, l.p, l.offen);
    }
    if (auto != null) _auto(canvas, b, auto!);
    if (ich != null) _marke(canvas, b, ich!, Neon.gelb, 2);
  }

  void _haeuser(Canvas canvas, Blick b) {
    final auge = b.auge;
    // Zoomed in, only the nearer city is drawn.
    final weit = min(sichtweite, max(400.0, kamera.abstand * 2.5));
    final liste = <(double, ({double h, List<Offset> p}))>[];
    for (final h in daten.haeuser) {
      final m = h.p.first;
      if ((m.dx - kamera.zielX).abs() > weit ||
          (m.dy - kamera.zielZ).abs() > weit) {
        continue;
      }
      final d = pow(m.dx - auge.x, 2) + pow(m.dy - auge.z, 2);
      liste.add((d.toDouble(), h));
    }
    liste.sort((a, b) => b.$1.compareTo(a.$1));
    final wand = Paint()..style = PaintingStyle.fill;
    final kante = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Neon.cyan.withValues(alpha: 0.55);
    final dach = Paint()..color = const Color(0xff241848);
    for (final (_, h) in liste) {
      final unten = [for (final q in h.p) b.kamera((x: q.dx, y: 0, z: q.dy))];
      final obenK = [for (final q in h.p) b.kamera((x: q.dx, y: h.h, z: q.dy))];
      if (unten.any((c) => c.z < Kamera.nah) ||
          obenK.any((c) => c.z < Kamera.nah)) {
        continue;
      }
      final u = [for (final c in unten) b.bild(c)];
      final o = [for (final c in obenK) b.bild(c)];
      // All walls back to front; the shade follows the wall's direction.
      final n = h.p.length;
      final wandListe = <(double, Path, double)>[];
      for (var i = 0; i < n; i++) {
        final j = (i + 1) % n;
        final a = h.p[i], c = h.p[j];
        final mx = (a.dx + c.dx) / 2 - auge.x, mz = (a.dy + c.dy) / 2 - auge.z;
        final laenge = (c - a).distance;
        if (laenge < 0.1) continue;
        final licht = 0.35 + 0.65 * ((c.dx - a.dx) / laenge).abs();
        final pfad = Path()
          ..moveTo(u[i].dx, u[i].dy)
          ..lineTo(u[j].dx, u[j].dy)
          ..lineTo(o[j].dx, o[j].dy)
          ..lineTo(o[i].dx, o[i].dy)
          ..close();
        wandListe.add((mx * mx + mz * mz, pfad, licht));
      }
      wandListe.sort((a, b) => b.$1.compareTo(a.$1));
      for (final (_, pfad, licht) in wandListe) {
        wand.color = Color.lerp(Neon.nacht, Neon.umgebung, licht)!;
        canvas.drawPath(pfad, wand);
        canvas.drawPath(pfad, kante..strokeWidth = 0.6);
      }
      final deckel = Path()..addPolygon(o, true);
      canvas.drawPath(deckel, dach);
      canvas.drawPath(deckel, kante..strokeWidth = 1);
    }
  }

  void _saeule(Canvas canvas, Blick b, Offset s) {
    final fuss = b.punkt((x: s.dx, y: 0, z: s.dy));
    final kopf = b.punkt((x: s.dx, y: 14, z: s.dy));
    if (fuss == null || kopf == null) return;
    canvas.drawLine(
      fuss,
      kopf,
      Paint()
        ..color = Neon.cyan
        ..strokeWidth = 3
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2),
    );
    canvas.drawCircle(kopf, 4, Paint()..color = Neon.cyan);
  }

  /// A small diamond on a short post.
  void _laden(Canvas canvas, Blick b, Offset s, bool offen) {
    final o = b.punkt((x: s.dx, y: 6, z: s.dy));
    if (o == null) return;
    final farbe = offen ? Neon.gelb : Neon.textMatt;
    final raute = Path()
      ..moveTo(o.dx, o.dy - 5)
      ..lineTo(o.dx + 4, o.dy)
      ..lineTo(o.dx, o.dy + 5)
      ..lineTo(o.dx - 4, o.dy)
      ..close();
    if (offen) {
      canvas.drawPath(
        raute,
        Paint()
          ..color = farbe.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    canvas.drawPath(raute, Paint()..color = farbe);
  }

  /// The parked own car: a marker with a short line where its front points.
  void _auto(Canvas canvas, Blick b, Offset p) {
    final yaw = autoYaw;
    if (yaw != null) {
      // Godot yaw: forward is -z turned by yaw.
      final vorn = p + Offset(-sin(yaw), -cos(yaw)) * 6;
      final a = b.punkt((x: p.dx, y: 4, z: p.dy));
      final c = b.punkt((x: vorn.dx, y: 4, z: vorn.dy));
      if (a != null && c != null) {
        canvas.drawLine(
          a,
          c,
          Paint()
            ..color = Neon.gruen
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    _marke(canvas, b, p, Neon.gruen, 4);
  }

  void _marke(Canvas canvas, Blick b, Offset p, Color farbe, double hoehe) {
    final o = b.punkt((x: p.dx, y: hoehe, z: p.dy));
    if (o == null) return;
    canvas.drawCircle(
      o,
      11,
      Paint()
        ..color = farbe.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(o, 6, Paint()..color = farbe);
  }

  @override
  bool shouldRepaint(Karte3dMaler alt) =>
      alt.version != version ||
      alt.daten != daten ||
      alt.route != route ||
      alt.ich != ich ||
      alt.auto != auto ||
      alt.autoYaw != autoYaw ||
      alt.laeden.length != laeden.length;
}
