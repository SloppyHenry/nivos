import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Colours of the game's `NeonPalette` (src/core/neon_palette.gd, game repo).
abstract final class Neon {
  static const nacht = Color(0xff07040f);
  static const nebel = Color(0xff1a0b33);
  static const dunst = Color(0xff2e1a5c);
  static const umgebung = Color(0xff2a2150);
  static const mond = Color(0xffe8e2ff);
  static const text = Color(0xffe9e4ff);
  static const textMatt = Color(0xff8c84b0);
  static const pink = Color(0xffff2fd0);
  static const cyan = Color(0xff22e7ff);
  static const violett = Color(0xffa05cff);
  static const gelb = Color(0xffffe14a);
  static const gruen = Color(0xff7cff4f);
  static const orange = Color(0xffff6a2a);
  static const fensterWarm = Color(0xffffd38a);
  static const fensterKalt = Color(0xff8fe8ff);
  static const fensterMagenta = Color(0xffff8bf0);
}

/// Font families of the game: IBM Plex Sans for labels/text, IBM Plex Mono for numbers/clocks.
abstract final class Schrift {
  static const pixel = 'Plex';
  static const text = 'Plex';
  static const mono = 'PlexMono';
}

const akzente = [
  '#a05cff',
  '#ff2fd0',
  '#22e7ff',
  '#ffe14a',
  '#7cff4f',
  '#ff6a2a',
];

const hintergruende = ['standard', 'nacht', 'daemmerung', 'gitter'];

/// Corner radius of app icons, tiles and panels.
const rundung = 14.0;

Color farbe(Object? hex, [Color sonst = Neon.violett]) {
  final text = '$hex';
  final wert = text.length == 7
      ? int.tryParse(text.substring(1), radix: 16)
      : null;
  return wert == null ? sonst : Color(0xff000000 | wert);
}

/// Calm Nivo Glass glow around a panel or tile.
List<BoxShadow> leuchten(Color c, [double staerke = 1]) => [
  BoxShadow(
    color: c.withValues(alpha: 0.24 * staerke),
    blurRadius: 12,
    spreadRadius: 0.5,
  ),
];

/// Subtle text accent glow (used sparingly for active clock/metrics).
List<Shadow> textLeuchten(Color c, [double staerke = 1]) => [
  Shadow(color: c.withValues(alpha: 0.42 * staerke), blurRadius: 8),
];

/// Calm Plex Sans Medium heading/label style matching the in-game Nivo Glass HUD.
TextStyle pixelStil(Color c, {double groesse = 12, bool glow = true}) =>
    TextStyle(
      fontFamily: Schrift.text,
      fontWeight: FontWeight.w500,
      fontSize: groesse,
      color: c,
      letterSpacing: 0.35,
      height: 1.2,
      shadows: glow ? textLeuchten(c, 0.35) : null,
    );

/// A dark Nivo Glass panel with a thin violet/accent edge and soft glow.
ShapeDecoration glas(
  BuildContext context,
  Color kante, {
  double radius = rundung,
  double staerke = 0.6,
}) {
  final dunkel = Theme.of(context).brightness == Brightness.dark;
  final glasFuellung = Color.lerp(Neon.nacht, Neon.nebel, 0.28)!;
  return ShapeDecoration(
    color: dunkel
        ? glasFuellung.withValues(alpha: 0.86)
        : Colors.white.withValues(alpha: 0.84),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: kante.withValues(alpha: 0.58), width: 1.1),
    ),
    shadows: leuchten(kante, staerke),
  );
}

ThemeData thema(Color akzent, Brightness hell) {
  final dunkel = hell == Brightness.dark;
  final schema = ColorScheme.fromSeed(
    seedColor: akzent,
    brightness: hell,
    surface: dunkel ? Neon.nacht : const Color(0xfff4f0ff),
  );
  final kante = akzent.withValues(alpha: 0.6);
  final form = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10),
    side: BorderSide(color: kante),
  );
  final basis = ThemeData(brightness: hell, fontFamily: Schrift.text);
  final text = dunkel ? Neon.text : Neon.nacht;
  return basis.copyWith(
    colorScheme: schema.copyWith(
      primary: akzent,
      onPrimary: akzent.computeLuminance() > 0.35 ? Neon.nacht : Colors.white,
      onSurface: text,
      surfaceContainerHighest: dunkel ? Neon.nebel : const Color(0xffe6defc),
    ),
    scaffoldBackgroundColor: schema.surface,
    textTheme: basis.textTheme
        .apply(bodyColor: text, displayColor: text)
        .copyWith(
          displayLarge: TextStyle(
            fontFamily: Schrift.mono,
            fontWeight: FontWeight.w500,
            fontSize: 60,
            color: text,
            shadows: textLeuchten(akzent, 0.6),
          ),
        ),
    cardTheme: CardThemeData(
      color: dunkel
          ? Color.lerp(Neon.nacht, Neon.nebel, 0.28)!.withValues(alpha: 0.86)
          : Colors.white.withValues(alpha: 0.9),
      shadowColor: akzent.withValues(alpha: 0.28),
      elevation: dunkel ? 2 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(rundung - 2),
        side: BorderSide(color: akzent.withValues(alpha: 0.45)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dunkel
          ? Color.lerp(Neon.nacht, Neon.nebel, 0.32)
          : const Color(0xfff4f0ff),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(rundung),
        side: BorderSide(color: akzent.withValues(alpha: 0.55)),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: form,
      side: BorderSide(color: kante),
      selectedColor: akzent.withValues(alpha: 0.28),
      checkmarkColor: akzent,
      labelStyle: TextStyle(fontFamily: Schrift.text, color: text),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        shadowColor: akzent,
        elevation: 6,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: akzent),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: kante),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: akzent, width: 2),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? akzent : Neon.textMatt,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? akzent.withValues(alpha: 0.35)
            : (dunkel ? Neon.nebel : const Color(0xffe6defc)),
      ),
      trackOutlineColor: WidgetStatePropertyAll(kante),
    ),
    dividerTheme: DividerThemeData(
      color: akzent.withValues(alpha: 0.25),
      thickness: 1,
    ),
    listTileTheme: ListTileThemeData(iconColor: akzent),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dunkel ? Neon.nebel : const Color(0xfff4f0ff),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        side: BorderSide(color: akzent),
      ),
    ),
  );
}

/// The wallpaper `handy.hintergrund`: a night skyline with lit windows and neon edges.
class Hintergrund extends StatelessWidget {
  const Hintergrund({super.key, required this.id, required this.akzent});
  final String id;
  final Color akzent;

  @override
  Widget build(BuildContext context) {
    final hell = Theme.of(context).brightness == Brightness.light;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _Maler(id, akzent, hell),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _Maler extends CustomPainter {
  _Maler(this.id, this.akzent, this.hell);
  final String id;
  final Color akzent;
  final bool hell;

  @override
  void paint(Canvas canvas, Size size) {
    var farben = switch (id) {
      'nacht' => [Neon.nacht, Neon.nacht, Neon.nebel],
      'daemmerung' => [Neon.nebel, Neon.dunst, const Color(0xff8a2a6a)],
      'gitter' => [Neon.nacht, Neon.nebel, Neon.dunst],
      _ => [Neon.nacht, Neon.nebel, Neon.dunst],
    };
    if (hell) {
      farben = [for (final f in farben) Color.lerp(f, Colors.white, 0.72)!];
    }
    final alles = Offset.zero & size;
    canvas.drawRect(
      alles,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: farben,
        ).createShader(alles),
    );
    final zufall = math.Random(7);
    if (!hell) _sterne(canvas, size, zufall);
    if (id == 'gitter') _gitter(canvas, size);
    if (id != 'nacht') _horizont(canvas, size);
    _skyline(canvas, size, zufall);
  }

  void _sterne(Canvas canvas, Size size, math.Random r) {
    final p = Paint();
    for (var i = 0; i < 70; i++) {
      final x = (r.nextDouble() * size.width / 2).floorToDouble() * 2;
      final y = (r.nextDouble() * size.height * 0.55 / 2).floorToDouble() * 2;
      p.color = Neon.mond.withValues(alpha: 0.15 + r.nextDouble() * 0.5);
      canvas.drawRect(Rect.fromLTWH(x, y, 2, 2), p);
    }
  }

  void _horizont(Canvas canvas, Size size) {
    final y = size.height * 0.78;
    final band = Rect.fromLTWH(0, y - 120, size.width, 200);
    canvas.drawRect(
      band,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.bottomCenter,
          radius: 1.1,
          colors: [
            akzent.withValues(alpha: hell ? 0.25 : 0.38),
            akzent.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
  }

  /// A synthwave floor grid towards the horizon.
  void _gitter(Canvas canvas, Size size) {
    final horizont = size.height * 0.62;
    final linie = Paint()
      ..color = akzent.withValues(alpha: 0.55)
      ..strokeWidth = 1.2
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2);
    final mitte = size.width / 2;
    for (var i = -12; i <= 12; i++) {
      canvas.drawLine(
        Offset(mitte + i * 8, horizont),
        Offset(mitte + i * size.width / 5, size.height),
        linie,
      );
    }
    for (var s = 1; s < 14; s++) {
      final y = horizont + (size.height - horizont) * (s * s) / 196;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linie);
    }
  }

  void _skyline(Canvas canvas, Size size, math.Random r) {
    const hoehen = [5, 9, 6, 13, 7, 4, 11, 8, 5, 12, 6, 9];
    final breite = size.width / hoehen.length;
    final boden = size.height;
    final turm = Paint()..color = hell ? const Color(0xffd9d0f5) : Neon.nacht;
    final kante = Paint()
      ..color = akzent
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3);
    const fenster = [Neon.fensterWarm, Neon.fensterKalt, Neon.fensterMagenta];
    for (var i = 0; i < hoehen.length; i++) {
      final h = hoehen[i] * size.height / 58;
      final t = Rect.fromLTWH(i * breite, boden - h, breite - 3, h);
      canvas.drawRect(t, turm);
      if (i.isOdd || hoehen[i] > 10) {
        canvas.drawRect(Rect.fromLTWH(t.left, t.top, t.width, 2), kante);
      }
      // Pixel windows, some lit.
      final f = fenster[i % fenster.length];
      for (var y = t.top + 8; y < boden - 6; y += 9) {
        for (var x = t.left + 5; x < t.right - 6; x += 8) {
          if (r.nextDouble() > 0.32) continue;
          final p = Paint()
            ..color = f.withValues(alpha: hell ? 0.5 : 0.85)
            ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 1.5);
          canvas.drawRect(Rect.fromLTWH(x, y, 3, 4), p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Maler alt) =>
      alt.id != id || alt.akzent != akzent || alt.hell != hell;
}
