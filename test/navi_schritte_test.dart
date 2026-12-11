import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/apps/navi_schritte.dart';

void main() {
  final navi = <String, dynamic>{
    'punkte': [
      [0, 0],
      [100, 0],
      [100, 100],
    ],
    'schritte': [
      {'art': 'rechts', 'x': 100, 'z': 0, 'bei_m': 100},
      {'art': 'ziel', 'x': 100, 'z': 100, 'bei_m': 200},
    ],
  };

  test('measures the way along the route', () {
    expect(gefahrenM(navi['punkte'] as List, 40, 3), closeTo(40, 1e-9));
    expect(gefahrenM(navi['punkte'] as List, 102, 30), closeTo(130, 1e-9));
  });

  test('finds the next step for a position', () {
    expect(naechsterSchritt(navi, {'x': 40, 'z': 0})?['in_m'], 60);
    expect(naechsterSchritt(navi, {'x': 40, 'z': 0})?['art'], 'rechts');
    expect(naechsterSchritt(navi, {'x': 100, 'z': 50})?['art'], 'ziel');
    expect(naechsterSchritt(navi, {})?['in_m'], 100);
    expect(naechsterSchritt({'punkte': []}, {}), isNull);
  });

  test('rounds the time up to minutes', () {
    expect([minuten(0), minuten(60), minuten(61)], [1, 1, 2]);
  });
}
