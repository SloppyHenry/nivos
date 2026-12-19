import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_test.dart' show beenden, oeffnen, ruhig, starten;
import 'hilfe/ersatz.dart';

Future<void> mitApps(Ersatz ersatz) async {
  ersatz.nachricht({
    'typ': 'handy_geaendert',
    'handy': handy({
      'installiert': [
        'einstellungen',
        'status',
        'store',
        'inventar',
        'wohnung',
      ],
    }),
  });
}

Map<String, dynamic> wohnungStand() => {
  'typ': 'wohnung_stand',
  'besitzer': 'k1',
  'stand': {
    'typ': 'innen/wohnen/einzimmer',
    'wand': 'wand_standard',
    'wand_name': 'Rauputz',
    'boden': 'boden_standard',
    'boden_name': 'Laminat',
    'raum': {'breite': 5.0, 'tiefe': 7.0, 'tuer_x': -1.5, 'tuer_z': -3.5},
    'moebel': [
      {
        'uid': 'm1',
        'teil': 'bett_billig',
        'name': 'Bett billig',
        'x': 0.0,
        'z': 0.0,
        'rot': 0,
        'breite': 2.0,
        'tiefe': 2.0,
        'montage': 'boden',
        'erloes': 42,
      },
    ],
    'waende': [],
    'oberflaechen': [
      {'id': 'wand_standard', 'name': 'Rauputz', 'art': 'wand', 'preis': 0},
      {'id': 'wand_cyber', 'name': 'Cyber', 'art': 'wand', 'preis': 60},
    ],
  },
};

void main() {
  testWidgets('inventory sells and throws away one piece', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'inventar');
    expect(find.text('Pommes-Tüte'), findsOneWidget);
    await t.tap(find.byKey(const Key('wegwerfen_pommes')));
    final m = ersatz.gesendet.last;
    expect(
      [m['typ'], m['aktion'], m['gegenstand'], m['anzahl']],
      ['gegenstand_aktion', 'wegwerfen', 'pommes', 1],
    );
    await beenden(t, nivos);
  });

  testWidgets('home: floor plan, sell a piece, change the wall', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'wohnung');
    expect(ersatz.typen(), contains('wohnung_holen'));
    ersatz.nachricht(wohnungStand());
    await ruhig(t);
    await t.tap(find.byKey(const Key('grundriss')));
    await ruhig(t);
    expect(find.text('Bett billig'), findsOneWidget);
    await t.tap(find.byKey(const Key('stueck_verkaufen')));
    final weg = ersatz.gesendet.last;
    expect(
      [weg['typ'], weg['aktion']['art'], weg['aktion']['uid']],
      ['wohnung_aendern', 'entfernen', 'm1'],
    );
    await t.scrollUntilVisible(find.byKey(const Key('flaechen_wand')), 200);
    await ruhig(t);
    await t.tap(find.byKey(const Key('flaechen_wand')));
    await ruhig(t);
    await t.ensureVisible(find.byKey(const Key('flaeche_wand_cyber')));
    await ruhig(t);
    await t.tap(find.byKey(const Key('flaeche_wand_cyber')));
    expect(ersatz.gesendet.last['aktion'], {
      'art': 'oberflaeche',
      'oberflaeche': 'wand_cyber',
    });
    await beenden(t, nivos);
  });
}
