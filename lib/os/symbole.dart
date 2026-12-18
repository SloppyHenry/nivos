import 'package:flutter/material.dart';

import 'thema.dart';

/// Pixel glyphs on a 12 × 12 grid, like the game's build bar icons. `#` is lit.
const pixelGlyphen = <String, List<String>>{
  'einstellungen': [
    '............',
    '..#...#...#.',
    '..#...#...#.',
    '.###..#...#.',
    '.###..#..###',
    '..#...#..###',
    '..#..###..#.',
    '..#..###..#.',
    '..#...#...#.',
    '..#...#...#.',
    '..#...#...#.',
    '............',
  ],
  'status': [
    '............',
    '.........##.',
    '.........##.',
    '.........##.',
    '......##.##.',
    '......##.##.',
    '......##.##.',
    '...##.##.##.',
    '...##.##.##.',
    '...##.##.##.',
    '............',
    '.##########.',
  ],
  'kontakte': [
    '............',
    '....####....',
    '...######...',
    '...######...',
    '...######...',
    '....####....',
    '............',
    '..########..',
    '.##########.',
    '.##########.',
    '.##########.',
    '............',
  ],
  'nachrichten': [
    '............',
    '.##########.',
    '.#........#.',
    '.#.######.#.',
    '.#........#.',
    '.#.####...#.',
    '.#........#.',
    '.##########.',
    '...##.......',
    '...#........',
    '............',
    '............',
  ],
  'store': [
    '............',
    '....####....',
    '...#....#...',
    '...#....#...',
    '.##########.',
    '.#........#.',
    '.#.#....#.#.',
    '.#..####..#.',
    '.#........#.',
    '.#........#.',
    '.##########.',
    '............',
  ],
  'kamera': [
    '............',
    '............',
    '....###.....',
    '.##########.',
    '.#...##...#.',
    '.#..#..#..#.',
    '.#..#..#..#.',
    '.#...##...#.',
    '.#........#.',
    '.##########.',
    '............',
    '............',
  ],
  'jobs': [
    '............',
    '............',
    '....####....',
    '....#..#....',
    '.##########.',
    '.#........#.',
    '.#........#.',
    '.####..####.',
    '.#........#.',
    '.#........#.',
    '.##########.',
    '............',
  ],
  'auftraege': [
    '............',
    '....####....',
    '.###....###.',
    '.#..####..#.',
    '.#........#.',
    '.#.##.###.#.',
    '.#........#.',
    '.#.##.##..#.',
    '.#........#.',
    '.#.##.###.#.',
    '.##########.',
    '............',
  ],
  'eauto': [
    '............',
    '............',
    '...######...',
    '..#..#...#..',
    '.#...#....#.',
    '.##########.',
    '.#.##..##.#.',
    '.##########.',
    '..##....##..',
    '..##....##..',
    '............',
    '............',
  ],
  'laden': [
    '............',
    '.######.....',
    '.#....#..#..',
    '.#..#.#..#..',
    '.#.##.#.##..',
    '.#.####.#...',
    '.#..##..#...',
    '.#..#.#.#...',
    '.#....###...',
    '.######.....',
    '.######.....',
    '............',
  ],
  'navi': [
    '............',
    '.....##.....',
    '.....##.....',
    '....####....',
    '....####....',
    '...######...',
    '...######...',
    '..###..###..',
    '..##....##..',
    '.##......##.',
    '.#........#.',
    '............',
  ],
  'taxi': [
    '............',
    '....####....',
    '....#..#....',
    '...######...',
    '..#......#..',
    '.##########.',
    '.#.##..##.#.',
    '.##########.',
    '.##########.',
    '..##....##..',
    '..##....##..',
    '............',
  ],
  'inventar': [
    '............',
    '....####....',
    '...#....#...',
    '..########..',
    '.#........#.',
    '.#..####..#.',
    '.#..#..#..#.',
    '.#..####..#.',
    '.#........#.',
    '.#........#.',
    '..########..',
    '............',
  ],
  'wohnung': [
    '............',
    '.....##.....',
    '....####....',
    '...######...',
    '..########..',
    '.##########.',
    '..#......#..',
    '..#.##...#..',
    '..#.##.#.#..',
    '..#....#.#..',
    '..########..',
    '............',
  ],
  'shop': [
    '............',
    '....####....',
    '...#....#...',
    '...#....#...',
    '.##########.',
    '.#........#.',
    '.#..#..#..#.',
    '.#........#.',
    '.#........#.',
    '.#........#.',
    '.##########.',
    '............',
  ],
  'rechner': [
    '............',
    '..########..',
    '..#......#..',
    '..#.####.#..',
    '..#......#..',
    '..#.#..#.#..',
    '..#......#..',
    '..#.#..#.#..',
    '..#......#..',
    '..#.#..#.#..',
    '..########..',
    '............',
  ],
  'wuerfel': [
    '............',
    '.##########.',
    '.#........#.',
    '.#.#....#.#.',
    '.#........#.',
    '.#...##...#.',
    '.#...##...#.',
    '.#........#.',
    '.#.#....#.#.',
    '.#........#.',
    '.##########.',
    '............',
  ],
  'neonlicht': [
    '............',
    '....####....',
    '...#....#...',
    '..#......#..',
    '..#..##..#..',
    '..#..##..#..',
    '...#....#...',
    '....#..#....',
    '....####....',
    '....####....',
    '.....##.....',
    '............',
  ],
  'plus': [
    '............',
    '............',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '..########..',
    '..########..',
    '.....##.....',
    '.....##.....',
    '.....##.....',
    '............',
    '............',
  ],
};

/// A pixel glyph with neon glow; falls back to [ersatz] if there is none for [id].
class PixelSymbol extends StatelessWidget {
  const PixelSymbol(
    this.id, {
    super.key,
    required this.farbe,
    this.groesse = 30,
    this.ersatz,
  });
  final String id;
  final Color farbe;
  final double groesse;
  final IconData? ersatz;

  @override
  Widget build(BuildContext context) {
    final glyphe = pixelGlyphen[id];
    if (glyphe == null) {
      return Icon(
        ersatz ?? Icons.apps,
        color: farbe,
        size: groesse,
        shadows: textLeuchten(farbe),
      );
    }
    return CustomPaint(
      size: Size.square(groesse),
      painter: _GlyphMaler(glyphe, farbe),
    );
  }
}

class _GlyphMaler extends CustomPainter {
  _GlyphMaler(this.glyphe, this.farbe);
  final List<String> glyphe;
  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) {
    final zelle = size.width / 12;
    final pfad = Path();
    for (var y = 0; y < glyphe.length; y++) {
      final zeile = glyphe[y];
      for (var x = 0; x < zeile.length; x++) {
        if (zeile[x] == '#') {
          pfad.addRect(Rect.fromLTWH(x * zelle, y * zelle, zelle, zelle));
        }
      }
    }
    canvas.drawPath(
      pfad,
      Paint()
        ..color = farbe.withValues(alpha: 0.85)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, zelle * 1.3),
    );
    canvas.drawPath(
      pfad,
      Paint()..color = Color.lerp(farbe, Colors.white, 0.35)!,
    );
  }

  @override
  bool shouldRepaint(_GlyphMaler alt) =>
      alt.farbe != farbe || alt.glyphe != glyphe;
}

/// A square app icon with rounded corners, a neon edge and glow.
class Kachel extends StatelessWidget {
  const Kachel({
    super.key,
    required this.id,
    required this.farbe,
    this.groesse = 60,
    this.ersatz,
    this.hell = 1,
  });
  final String id;
  final Color farbe;
  final double groesse;
  final IconData? ersatz;

  /// Glow strength (brighter while pressed or dragged).
  final double hell;

  @override
  Widget build(BuildContext context) => Container(
    width: groesse,
    height: groesse,
    decoration: ShapeDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(Neon.nacht, farbe, 0.28)!, Neon.nacht],
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(groesse * 0.27),
        side: BorderSide(color: farbe, width: 1.6),
      ),
      shadows: leuchten(farbe, 0.8 * hell),
    ),
    alignment: Alignment.center,
    child: PixelSymbol(
      id,
      farbe: farbe,
      groesse: groesse * 0.52,
      ersatz: ersatz,
    ),
  );
}
