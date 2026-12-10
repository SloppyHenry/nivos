import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// What the face tracking sees, on the device only. Probabilities 0–1.
class Mimik {
  const Mimik({
    this.laecheln = 0,
    this.augeLinks = 1,
    this.augeRechts = 1,
    this.mund = 0,
    this.neigung = 0,
  });
  final double laecheln;
  final double augeLinks;
  final double augeRechts;

  /// How far the mouth is open.
  final double mund;

  /// Head tilt in degrees.
  final double neigung;
}

/// The cells of the game's `MonitorFace` atlas that a face can produce.
String ausdruck(Mimik m) {
  final links = m.augeLinks < 0.3, rechts = m.augeRechts < 0.3;
  if (links && rechts) return 'augen_zu';
  if (links != rechts && (m.augeLinks - m.augeRechts).abs() > 0.4) {
    return 'zwinkern';
  }
  if (m.mund > 0.6) return m.laecheln > 0.6 ? 'lachen' : 'ueberrascht';
  if (m.mund > 0.3) return 'sprechen_1';
  if (m.laecheln > 0.7) return 'froh';
  if (m.neigung.abs() > 18) return 'verwirrt';
  return 'neutral';
}

/// Where expressions come from. [starten] returns null if this device cannot track faces.
abstract class MimikQuelle {
  Future<Stream<Mimik>?> starten();
  Future<void> stoppen();
}

class KeineMimik implements MimikQuelle {
  @override
  Future<Stream<Mimik>?> starten() async => null;

  @override
  Future<void> stoppen() async {}
}

/// Same order as `MonitorFace.CELLS` in the game.
const zellen = [
  'neutral', 'froh', 'lachen', 'muede', 'wuetend', 'traurig', //
  'verliebt', 'ueberrascht', 'zwinkern', 'augen_zu', 'sprechen_1', 'sprechen_2',
  'cool', 'schlafen', 'verwirrt', 'sterne', 'fehler', 'musik',
  'herz', 'ausrufe', 'frage', 'haken', 'laden', 'rauschen',
];

/// The mask atlas: 6×4 cells of 16×12 pixels, red = face colour, green = accent.
class GesichtsAtlas {
  GesichtsAtlas(this.rgba, this.breite);
  final Uint8List rgba;
  final int breite;

  static GesichtsAtlas? _geladen;

  static Future<GesichtsAtlas> laden() async {
    if (_geladen != null) return _geladen!;
    final daten = await rootBundle.load('assets/monitor_atlas_maske.png');
    final codec = await ui.instantiateImageCodec(daten.buffer.asUint8List());
    final bild = (await codec.getNextFrame()).image;
    final roh = await bild.toByteData();
    return _geladen = GesichtsAtlas(roh!.buffer.asUint8List(), bild.width);
  }
}

/// Avatar portrait: monitor head with the pixel face, on a simple torso.
class Portraet extends StatelessWidget {
  const Portraet({super.key, required this.zelle, this.atlas});
  final String zelle;
  final GesichtsAtlas? atlas;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: CustomPaint(
      painter: _Maler(zelle, atlas, Theme.of(context).colorScheme.primary),
    ),
  );
}

class _Maler extends CustomPainter {
  _Maler(this.zelle, this.atlas, this.akzent);
  final String zelle;
  final GesichtsAtlas? atlas;
  final Color akzent;

  @override
  void paint(Canvas canvas, Size size) {
    final e = size.width / 24;
    void block(double x, double y, double b, double h, Color f) =>
        canvas.drawRect(
          Rect.fromLTWH(x * e, y * e, b * e, h * e),
          Paint()..color = f,
        );
    block(0, 0, 24, 24, const Color(0xff1a0b33));
    // Torso, neck, antennae and monitor.
    block(6, 19, 12, 5, akzent.withValues(alpha: 0.8));
    block(10, 17, 4, 2, const Color(0xff6b4a3a));
    block(8, 1, 1, 3, const Color(0xff9a94b0));
    block(15, 1, 1, 3, const Color(0xff9a94b0));
    block(3, 4, 18, 14, const Color(0xff24202e));
    block(4, 5, 16, 12, const Color(0xff07040f));
    final a = atlas;
    final i = zellen.indexOf(zelle);
    if (a == null || i < 0) return;
    final x0 = i % 6 * 16, y0 = i ~/ 6 * 12;
    for (var y = 0; y < 12; y++) {
      for (var x = 0; x < 16; x++) {
        final p = ((y0 + y) * a.breite + x0 + x) * 4;
        final vorn = a.rgba[p] / 255, zweit = a.rgba[p + 1] / 255;
        if (vorn < 0.5 && zweit < 0.5) continue;
        block(
          4.0 + x,
          5.0 + y,
          1,
          1,
          zweit > vorn ? const Color(0xffff2fd0) : const Color(0xff22e6ff),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Maler alt) =>
      alt.zelle != zelle || alt.atlas != atlas || alt.akzent != akzent;
}
