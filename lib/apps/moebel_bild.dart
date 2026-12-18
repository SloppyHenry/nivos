import 'package:flutter/material.dart';

import '../os/thema.dart';

/// Picture of a furniture part (`assets/moebel/<teil>.png`, the game's catalog thumbnails
/// from `assets/textures/furniture_thumbs`, copied by `tools/moebel_bilder.sh`); an icon
/// where none exists.
class MoebelBild extends StatelessWidget {
  const MoebelBild(this.teil, {super.key, this.groesse = 56, this.rand});

  final String teil;
  final double groesse;
  final Color? rand;

  @override
  Widget build(BuildContext context) {
    final ersatz = Icon(Icons.chair, size: groesse * 0.5, color: Neon.textMatt);
    return Container(
      width: groesse,
      height: groesse,
      decoration: BoxDecoration(
        color: Neon.nebel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: rand ?? Neon.dunst),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/moebel/$teil.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
        errorBuilder: (_, _, _) => ersatz,
      ),
    );
  }
}

/// Kind label of a piece (sub group of the game's catalog), as the game's editor names it.
String moebelArt(Map<String, dynamic> m) {
  final teil = '${m['teil']}';
  if (teil.startsWith('tuer_')) return 'Türen';
  if (teil.startsWith('fenster_')) return 'Fenster';
  const namen = {
    'sofa': 'Sitzmöbel',
    'bett': 'Betten',
    'tisch': 'Tische',
    'regal': 'Regale',
    'kommode': 'Schränke',
    'buero': 'Büro',
    'pc': 'Gaming & PC',
    'lampe': 'Lampen',
    'kueche': 'Küche',
    'bad': 'Bad',
    'pflanze': 'Pflanzen',
    'kunst': 'Bilder',
    'deko': 'Deko',
    'neon_space': 'Neon',
  };
  final g = '${m['untergruppe']}';
  return namen[g] ??
      (g.isEmpty ? 'Sonstiges' : g[0].toUpperCase() + g.substring(1));
}
