import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/kern/zustand.dart';

import 'app_test.dart' show beenden, oeffnen, ruhig, starten;
import 'besitz_test.dart' show wohnungStand;
import 'hilfe/ersatz.dart';

/// Scrolls the widget with [key] into the middle of the list.
Future<void> mitte(WidgetTester t, String key) async {
  await Scrollable.ensureVisible(
    t.element(find.byKey(Key(key))),
    alignment: 0.5,
  );
  await t.pumpAndSettle();
}

Future<void> mitApps(Ersatz ersatz) async {
  ersatz.nachricht({
    'typ': 'handy_geaendert',
    'handy': handy({
      'installiert': ['einstellungen', 'status', 'store', 'wohnung', 'shop'],
    }),
  });
}

Map<String, dynamic> katalog({List<Map<String, dynamic>> lager = const []}) => {
  'typ': 'moebel_katalog',
  'katalog': {
    'max_menge': 10,
    'farben': ['standard', 'cyan'],
    'angebote': [
      {
        'teil': 'stuhl_holz',
        'name': 'Stuhl Holz',
        'kategorie': 'moebel',
        'untergruppe': 'sofa',
        'stil': 'standard',
        'montage': 'boden',
        'preis': 60,
        'erloes': 42,
        'breite': 0.5,
        'tiefe': 0.5,
        'hoehe': 0.9,
        'weg': 'beide',
        'selten': false,
      },
      {
        'teil': 'aquarium_neon',
        'name': 'Aquarium Neon',
        'kategorie': 'neon_space',
        'untergruppe': 'deko',
        'stil': 'luxus',
        'montage': 'boden',
        'preis': 590,
        'erloes': 413,
        'breite': 1.2,
        'tiefe': 0.48,
        'hoehe': 1.38,
        'weg': 'online',
        'selten': true,
      },
    ],
    'lager': lager,
  },
};

const stuhlImLager = {
  'teil': 'stuhl_holz',
  'farbe': 'standard',
  'anzahl': 2,
  'name': 'Stuhl Holz',
  'montage': 'boden',
  'breite': 0.5,
  'tiefe': 0.5,
  'erloes': 42,
};

void main() {
  test('storage follows catalog and apartment answers', () {
    final z = Zustand();
    z.anwenden(katalog(lager: [stuhlImLager]));
    expect(z.einrichtung.bestand('stuhl_holz'), 2);
    z.anwenden({
      ...wohnungStand(),
      'lager': [
        {'teil': 'stuhl_holz', 'farbe': 'standard', 'anzahl': 1},
      ],
    });
    expect(z.einrichtung.bestand('stuhl_holz'), 1);
    expect(
      z.einrichtung.lager.first['name'],
      'Stuhl Holz',
      reason: 'names kept',
    );
    expect(z.wohnung['moebel'], isNotEmpty);
    z.anwenden({
      'typ': 'wohnung_pruefung',
      'ergebnis': {
        'fehler': 'Dort steht schon etwas',
        'kosten': 0,
        'erstattung': 0,
      },
    });
    expect(z.einrichtung.pruefung['fehler'], 'Dort steht schon etwas');
  });

  testWidgets('shop: search, buy two, sell one from storage', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'shop');
    expect(ersatz.typen(), contains('moebel_katalog_holen'));
    ersatz.nachricht(katalog());
    await ruhig(t);
    expect(find.byKey(const Key('shop_aquarium_neon')), findsOneWidget);
    await t.enterText(find.byKey(const Key('shop_suche')), 'stuhl');
    await ruhig(t);
    expect(find.byKey(const Key('shop_aquarium_neon')), findsNothing);
    await t.tap(find.byKey(const Key('shop_stuhl_holz')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('menge_mehr')));
    await ruhig(t);
    expect(find.text('120 Gelt'), findsOneWidget);
    await t.tap(find.byKey(const Key('kaufen')));
    await t.pumpAndSettle();
    final kauf = ersatz.gesendet.last;
    expect(
      [
        kauf['typ'],
        kauf['aktion']['art'],
        kauf['aktion']['teil'],
        kauf['aktion']['menge'],
      ],
      ['wohnung_aendern', 'kaufen', 'stuhl_holz', 2],
    );
    ersatz.nachricht(katalog(lager: [stuhlImLager]));
    await ruhig(t);
    await t.tap(find.text('Mein Lager (2)'));
    await ruhig(t);
    await t.tap(find.byKey(const Key('lager_verkaufen_stuhl_holz')));
    expect(ersatz.gesendet.last['aktion'], {
      'art': 'lager_verkaufen',
      'teil': 'stuhl_holz',
      'farbe': 'standard',
      'menge': 1,
    });
    await beenden(t, nivos);
  });

  testWidgets('shop: not enough cash keeps buying off', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'shop');
    ersatz.nachricht(katalog());
    await ruhig(t);
    await t.tap(find.byKey(const Key('shop_aquarium_neon')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('zu_wenig')), findsOneWidget);
    final knopf = t.widget<FilledButton>(find.byKey(const Key('kaufen')));
    expect(knopf.onPressed, isNull);
    await beenden(t, nivos);
  });

  testWidgets('furnish: place from storage after the game says yes', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'wohnung');
    expect(
      ersatz.typen(),
      containsAll(['wohnung_holen', 'wohnungen_holen', 'moebel_katalog_holen']),
    );
    ersatz.nachricht(wohnungStand());
    ersatz.nachricht(katalog(lager: [stuhlImLager]));
    await ruhig(t);
    await t.tap(find.byKey(const Key('lager_stuhl_holz')));
    await ruhig(t);
    final frage = ersatz.gesendet.last;
    expect(
      [frage['typ'], frage['aktion']['art']],
      ['wohnung_pruefen', 'setzen'],
    );
    expect(
      t.widget<FilledButton>(find.byKey(const Key('geist_setzen'))).onPressed,
      isNull,
      reason: 'nothing before the answer',
    );
    ersatz.nachricht({
      'typ': 'wohnung_pruefung',
      'ergebnis': {
        'fehler': 'Dort steht schon etwas',
        'kosten': 0,
        'erstattung': 0,
      },
    });
    await ruhig(t);
    expect(find.text('Dort steht schon etwas'), findsOneWidget);
    await t.tap(find.byKey(const Key('geist_drehen')));
    await ruhig(t);
    expect(ersatz.gesendet.last['aktion']['rot'], 1);
    ersatz.nachricht({
      'typ': 'wohnung_pruefung',
      'ergebnis': {'fehler': '', 'kosten': 0, 'erstattung': 0},
    });
    await ruhig(t);
    expect(find.textContaining('aus dem Lager'), findsOneWidget);
    await t.tap(find.byKey(const Key('geist_setzen')));
    await ruhig(t);
    final setzen = ersatz.gesendet.last;
    expect(
      [setzen['typ'], setzen['aktion']['art'], setzen['aktion']['teil']],
      ['wohnung_aendern', 'setzen', 'stuhl_holz'],
    );
    await beenden(t, nivos);
  });

  testWidgets('furnish: store a piece, empty storage leads to the shop', (
    t,
  ) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'wohnung');
    ersatz.nachricht(wohnungStand());
    ersatz.nachricht(katalog());
    await ruhig(t);
    await t.tap(find.byKey(const Key('grundriss')));
    await ruhig(t);
    await t.tap(find.byKey(const Key('stueck_einlagern')));
    expect(ersatz.gesendet.last['aktion'], {'art': 'einlagern', 'uid': 'm1'});
    await ruhig(t);
    await t.ensureVisible(find.byKey(const Key('zum_shop')));
    await t.tap(find.byKey(const Key('zum_shop')));
    await ruhig(t);
    await ruhig(t);
    expect(find.byKey(const Key('shop_suche')), findsOneWidget);
    await beenden(t, nivos);
  });

  testWidgets(
    'furnish: choose a bought apartment, wall piece goes by auto spot',
    (t) async {
      const adr = 'altstadt/haus_a@10,20#2.1';
      final (ersatz, nivos) = await starten(t);
      await mitApps(ersatz);
      await ruhig(t);
      await oeffnen(t, 'wohnung');
      ersatz.nachricht(wohnungStand());
      ersatz.nachricht({
        'typ': 'wohnungen_liste',
        'liste': [
          {'adresse': '', 'name': 'Mein Zuhause', 'einrichtbar': true},
          {'adresse': adr, 'name': 'Altbau', 'einrichtbar': true},
          {'adresse': 'x#3.1', 'name': 'Vermietet', 'einrichtbar': false},
        ],
      });
      ersatz.nachricht(
        katalog(
          lager: [
            {...stuhlImLager, 'teil': 'bild_neon', 'montage': 'wand'},
          ],
        ),
      );
      await ruhig(t);
      await t.tap(find.byKey(const Key('wohnungen')));
      await ruhig(t);
      await t.ensureVisible(find.byKey(const Key('wohnung_$adr')));
      await ruhig(t);
      await t.tap(find.byKey(const Key('wohnung_$adr')));
      await ruhig(t);
      final holen = ersatz.gesendet.lastWhere(
        (m) => m['typ'] == 'wohnung_holen',
      );
      expect(holen['adresse'], adr);
      ersatz.nachricht(wohnungStand());
      await ruhig(t);
      expect(
        find.text('Lade Wohnung …'),
        findsOneWidget,
        reason: 'home ignored',
      );
      ersatz.nachricht({...wohnungStand(), 'adresse': adr});
      await ruhig(t);
      await t.scrollUntilVisible(
        find.byKey(const Key('lager_bild_neon')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await ruhig(t);
      await t.tap(find.byKey(const Key('lager_bild_neon')));
      await ruhig(t);
      final frage = ersatz.gesendet.lastWhere(
        (m) => m['typ'] == 'wohnung_pruefen',
      );
      expect([frage['adresse'], frage['aktion']['ort']], [adr, 'auto']);
      await beenden(t, nivos);
    },
  );

  testWidgets('furnish: switch a lamp from the phone', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'wohnung');
    final stand = wohnungStand();
    final moebel = Zustand.liste(stand['stand']['moebel']);
    moebel.first['nutzung'] = 'lampe';
    ersatz.nachricht({
      ...stand,
      'stand': {...stand['stand'], 'moebel': moebel, 'an': <String>[]},
    });
    ersatz.nachricht(katalog());
    await ruhig(t);
    await t.tap(find.byKey(const Key('grundriss')));
    await ruhig(t);
    await t.ensureVisible(find.byKey(const Key('stueck_schalten')));
    await t.tap(find.byKey(const Key('stueck_schalten')));
    await ruhig(t);
    final n = ersatz.gesendet.lastWhere((m) => m['typ'] == 'moebel_nutzen');
    expect([n['uid'], n['besitzer']], [moebel.first['uid'], '']);
    await beenden(t, nivos);
  });

  testWidgets('furnish: home value with parts, tips and goals', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'wohnung');
    final stand = wohnungStand();
    ersatz.nachricht({
      ...stand,
      'stand': {
        ...stand['stand'],
        'wohnwert': {
          'gesamt': 37,
          'stufe': 'Bude',
          'teile': [
            {'id': 'licht', 'name': 'Licht', 'punkte': 5, 'max': 15},
          ],
          'bereiche': [
            {'id': 'licht', 'name': 'Licht', 'da': false},
          ],
          'tipps': ['Es fehlt eine Lampe'],
          'ziele': [
            {
              'id': 'erste_kueche',
              'name': 'Erste eigene Küche',
              'belohnung': 150,
              'erreicht': true,
            },
          ],
        },
      },
    });
    await ruhig(t);
    expect(find.textContaining('Wohnwert · Bude'), findsOneWidget);
    await t.tap(find.byKey(const Key('wohnwert')));
    await ruhig(t);
    expect(find.text('Es fehlt eine Lampe'), findsOneWidget);
    expect(find.text('150 Gelt'), findsOneWidget);
    await beenden(t, nivos);
  });

  testWidgets('visit: someone rings, open from the phone, set the right', (
    t,
  ) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'wohnung');
    ersatz.nachricht(wohnungStand());
    ersatz.nachricht({
      'typ': 'besuch_stand',
      'besuch': {
        'besitzer': 'k1',
        'ergebnis': 'klingelt',
        'besucher': 'p2',
        'besucher_name': 'Ben',
      },
    });
    await ruhig(t);
    await t.ensureVisible(find.byKey(const Key('oeffnen_p2')));
    await t.tap(find.byKey(const Key('oeffnen_p2')));
    await ruhig(t);
    final auf = ersatz.gesendet.lastWhere((m) => m['typ'] == 'besuch');
    expect([auf['aktion'], auf['besucher']], ['einlassen', 'p2']);
    await t.ensureVisible(find.text('Alle'));
    await t.tap(find.text('Alle'));
    await ruhig(t);
    final recht = ersatz.gesendet.lastWhere((m) => m['typ'] == 'besuch');
    expect([recht['aktion'], recht['wert']], ['recht', 'alle']);
    await beenden(t, nivos);
  });

  testWidgets('templates: save, check and share', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'wohnung');
    final stand = wohnungStand();
    ersatz.nachricht({
      ...stand,
      'stand': {
        ...stand['stand'],
        'vorlagen': [
          {'name': 'Ecke', 'moebel': []},
        ],
        'bericht': {
          'gesetzt': 1,
          'aus_lager': 1,
          'gekauft': 0,
          'fehlend': [
            {'teil': 'stuhl_holz', 'preis': 60},
          ],
          'fehlend_preis': 60,
          'passt_nicht': [],
        },
      },
    });
    await ruhig(t);
    await t.ensureVisible(find.byKey(const Key('vorlagen')));
    await t.tap(find.byKey(const Key('vorlagen')));
    await ruhig(t);
    expect(find.textContaining('stuhl_holz'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('vorlage_pruefen_Ecke')));
    await t.tap(find.byKey(const Key('vorlage_pruefen_Ecke')));
    await ruhig(t);
    final a = ersatz.gesendet.lastWhere((m) => m['typ'] == 'wohnung_aendern');
    expect(
      [a['aktion']['art'], a['aktion']['probe']],
      ['vorlage_anwenden', true],
    );
    await t.ensureVisible(find.byKey(const Key('vorlage_speichern')));
    await ruhig(t);
    await t.tap(find.byKey(const Key('vorlage_speichern')));
    await ruhig(t);
    final s = ersatz.gesendet.lastWhere((m) => m['typ'] == 'wohnung_aendern');
    expect(s['aktion']['art'], 'vorlage_speichern');
    await beenden(t, nivos);
  });

  testWidgets('mood: scenes, lamp colour and a neon sign text', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'wohnung');
    final stand = wohnungStand();
    final inner = Map<String, dynamic>.from(stand['stand'] as Map);
    ersatz.nachricht({
      ...stand,
      'stand': {
        ...inner,
        'moebel': [
          ...Zustand.liste(inner['moebel']),
          {
            'uid': 'l1',
            'teil': 'lampe_x',
            'name': 'Lampe X',
            'nutzung': 'lampe',
            'x': 0.0,
            'z': 0.0,
            'rot': 0,
          },
          {
            'uid': 's1',
            'teil': 'wand_neonschild_herz',
            'name': 'Neonschild',
            'nutzung': '',
            'x': 0.0,
            'z': 0.0,
            'rot': 0,
          },
        ],
        'licht': {
          'l1': {'farbe': 'warm', 'hell': 70},
        },
        'szenen': {
          'lesen': {'an': [], 'licht': {}},
        },
      },
    });
    await ruhig(t);
    await mitte(t, 'stimmung');
    await t.tap(find.byKey(const Key('stimmung')));
    await ruhig(t);
    Map<String, dynamic> letzte() =>
        ersatz.gesendet.lastWhere(
              (m) => m['typ'] == 'wohnung_aendern',
            )['aktion']
            as Map<String, dynamic>;
    await mitte(t, 'szene_party');
    await t.tap(find.byKey(const Key('szene_party')));
    await ruhig(t);
    expect([letzte()['art'], letzte()['name']], ['szene', 'party']);
    expect(find.byKey(const Key('szene_lesen')), findsOneWidget);
    await mitte(t, 'farbe_l1_pink');
    await t.tap(find.byKey(const Key('farbe_l1_pink')));
    await ruhig(t);
    expect(
      [letzte()['art'], letzte()['farbe'], letzte()['hell']],
      ['licht', 'pink', 70],
    );
    await mitte(t, 'heller_l1');
    await t.tap(find.byKey(const Key('heller_l1')));
    await ruhig(t);
    expect(letzte()['hell'], 90);
    await mitte(t, 'schild_text_s1');
    await t.enterText(find.byKey(const Key('schild_text_s1')), 'Hallo');
    await mitte(t, 'schild_setzen_s1');
    await t.tap(find.byKey(const Key('schild_setzen_s1')));
    await ruhig(t);
    expect(
      [letzte()['art'], letzte()['text'], letzte()['uid']],
      ['schild', 'Hallo', 's1'],
    );
    await beenden(t, nivos);
  });

  testWidgets('collection: daily offer, progress and trophies', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    await ruhig(t);
    await oeffnen(t, 'wohnung');
    final stand = wohnungStand();
    ersatz.nachricht({
      ...stand,
      'stand': {
        ...(stand['stand'] as Map<String, dynamic>),
        'sammlung': {
          'besessen': 4,
          'gesamt': 180,
          'tagesangebot': [
            {
              'teil': 'aquarium_neon',
              'name': 'Aquarium Neon',
              'selten': true,
              'normal': 590,
              'preis': 442,
              'gekauft': false,
            },
            {
              'teil': 'sofa_x',
              'name': 'Sofa X',
              'selten': false,
              'normal': 300,
              'preis': 225,
              'gekauft': true,
            },
          ],
          'stile': [
            {'stil': 'luxus', 'besessen': 1, 'gesamt': 18},
          ],
          'trophaeen': [
            {
              'id': 'wohnwert_50',
              'name': 'Wohnwert 50',
              'stueck': 'Aquarium',
              'erreicht': true,
            },
          ],
        },
      },
    });
    await ruhig(t);
    await mitte(t, 'sammlung');
    await t.tap(find.byKey(const Key('sammlung')));
    await ruhig(t);
    expect(find.byKey(const Key('trophae_wohnwert_50')), findsOneWidget);
    await mitte(t, 'tageskauf_aquarium_neon');
    await t.tap(find.byKey(const Key('tageskauf_aquarium_neon')));
    await ruhig(t);
    final a = ersatz.gesendet.lastWhere((m) => m['typ'] == 'wohnung_aendern');
    expect(
      [a['aktion']['art'], a['aktion']['teil']],
      ['tageskauf', 'aquarium_neon'],
    );
    final bought = t.widget<FilledButton>(
      find.byKey(const Key('tageskauf_sofa_x')),
    );
    expect(bought.onPressed, isNull, reason: 'bought today');
    await beenden(t, nivos);
  });
}
