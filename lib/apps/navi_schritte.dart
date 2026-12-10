import 'dart:math';

import 'package:flutter/material.dart';

/// Turn-by-turn steps of a route from the server (`schritte`, see the game's
/// docs/concepts/PHASE4_MOBIL.md): which one comes next for a position, and how to show it.

/// Text (German original, translated by `context.t`) and icon per step kind.
const schrittArten = <String, (String, IconData)>{
  'links': ('Links abbiegen', Icons.turn_left),
  'rechts': ('Rechts abbiegen', Icons.turn_right),
  'leicht_links': ('Leicht links', Icons.turn_slight_left),
  'leicht_rechts': ('Leicht rechts', Icons.turn_slight_right),
  'scharf_links': ('Scharf links', Icons.turn_sharp_left),
  'scharf_rechts': ('Scharf rechts', Icons.turn_sharp_right),
  'wenden': ('Wenden', Icons.u_turn_left),
  'ziel': ('Ziel erreichen', Icons.flag),
};

/// Metres along [punkte] ([x, z] pairs) to the spot nearest to ([x], [z]).
double gefahrenM(List punkte, double x, double z) {
  var best = double.infinity;
  var gefahren = 0.0;
  var weg = 0.0;
  for (var i = 0; i + 1 < punkte.length; i++) {
    final ax = (punkte[i][0] as num).toDouble(),
        az = (punkte[i][1] as num).toDouble();
    final bx = (punkte[i + 1][0] as num).toDouble(),
        bz = (punkte[i + 1][1] as num).toDouble();
    final sx = bx - ax, sz = bz - az;
    final len2 = sx * sx + sz * sz;
    final t = len2 < 1e-9
        ? 0.0
        : (((x - ax) * sx + (z - az) * sz) / len2).clamp(0.0, 1.0);
    final px = ax + sx * t, pz = az + sz * t;
    final d = sqrt((x - px) * (x - px) + (z - pz) * (z - pz));
    final len = sqrt(len2);
    if (d < best) {
      best = d;
      gefahren = weg + len * t;
    }
    weg += len;
  }
  return gefahren;
}

/// The next step of [navi] for position [ort] ({x, z}) with `in_m`, the metres to it; without
/// a position the first step. null if there are no steps left.
Map<String, dynamic>? naechsterSchritt(
  Map<String, dynamic> navi,
  Map<String, dynamic> ort,
) {
  final schritte = navi['schritte'];
  final punkte = navi['punkte'];
  if (schritte is! List || punkte is! List || schritte.isEmpty) return null;
  final gefahren = ort['x'] is num && ort['z'] is num
      ? gefahrenM(
          punkte,
          (ort['x'] as num).toDouble(),
          (ort['z'] as num).toDouble(),
        )
      : 0.0;
  for (final s in schritte) {
    if (s is! Map) continue;
    final bei = (s['bei_m'] as num? ?? 0).toDouble();
    if (bei > gefahren - 5) {
      return {
        ...Map<String, dynamic>.from(s),
        'in_m': max(0, (bei - gefahren).round()),
      };
    }
  }
  return null;
}

/// Minutes for [sekunden], at least 1.
int minuten(num sekunden) => max(1, (sekunden / 60).ceil());
