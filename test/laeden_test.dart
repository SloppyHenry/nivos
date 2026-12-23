import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/apps/laeden.dart' show ladenSymbol;
import 'package:nivos/kern/zustand.dart';

import 'app_test.dart' show beenden, oeffnen, ruhig, starten;
import 'besitz_test.dart' show mitApps;
import 'hilfe/ersatz.dart';
import 'mobil_test.dart' show eauto, mitAuto, stadtplanBild;

/// The answer to `laeden_holen` (PROTOCOL.md "Shops").
Map<String, dynamic> laedenAntwort({bool an = true, int anfrageId = 5}) => {
  'typ': 'laeden',
  'anfrage_id': anfrageId,
  'laeden': {
    'an': an,
    'preis_prozent': 120,
    'orte': [
      {
        'id': 'ramen@12_-40',
        'art': 'ramen',
        'name': 'Ramen-Bar',
        'x': 12.0,
        'z': -38.5,
        'offen': true,
        'oeffnet': 17,
        'schliesst': 6,
      },
      {
        'id': 'kleidung@200_200',
        'art': 'kleidung',
        'name': 'Modeladen',
        'x': 200.0,
        'z': 200.0,
        'offen': false,
        'oeffnet': 10,
        'schliesst': 24,
      },
      {
        'id': 'automat@20_0',
        'art': 'automat',
        'name': 'Automat',
        'x': 20.0,
        'z': 0.0,
        'offen': true,
        'oeffnet': 0,
        'schliesst': 0,
      },
    ],
    'arten': [
      {
        'id': 'ramen',
        'name': 'Ramen-Bar',
        'schild': 'RAMEN',
        'oeffnet': 17,
        'schliesst': 6,
        'sortiment': [
          {
            'id': 'ramen',
            'art': 'gegenstand',
            'name': 'Ramen-Schale',
            'preis': 11,
            'max': 5,
            'ansehen': 0,
          },
        ],
      },
      {
        'id': 'kleidung',
        'name': 'Modeladen',
        'schild': 'MODE',
        'oeffnet': 10,
        'schliesst': 24,
        'sortiment': [
          {
            'id': 'bomber_lila',
            'art': 'kleidung',
            'name': 'Bomberjacke Lila',
            'preis': 144,
            'max': 1,
            'ansehen': 0,
          },
          {
            'id': 'mantel_bordeaux',
            'art': 'kleidung',
            'name': 'Mantel Bordeaux',
            'preis': 288,
            'max': 1,
            'ansehen': 40,
          },
        ],
      },
      {
        'id': 'automat',
        'name': 'Automat',
        'schild': '',
        'oeffnet': 0,
        'schliesst': 0,
        'sortiment': [
          {
            'id': 'limo',
            'art': 'gegenstand',
            'name': 'Limo',
            'preis': 2,
            'max': 5,
            'ansehen': 0,
          },
        ],
      },
    ],
  },
};

Future<void> imNavi(WidgetTester t, Ersatz ersatz) async {
  await mitAuto(ersatz, eauto());
  await ruhig(t);
  await oeffnen(t, 'navi');
  ersatz.nachricht(stadtplanBild());
  ersatz.nachricht({
    'typ': 'ort',
    'anfrage_id': 2,
    'ort': {'x': 10.0, 'z': 0.0, 'yaw': 0.0, 'modus': 1},
  });
  await ruhig(t);
}

Map<String, dynamic> holen(Ersatz e) =>
    e.gesendet.lastWhere((m) => m['typ'] == 'laeden_holen');

void main() {
  test('state keeps shops and the collection; quiet refusals', () {
    final z = Zustand();
    expect([z.laedenAn, z.ladenOrte, z.sammlung], [true, [], []]);
    z.anwenden({
      'typ': 'leben_geaendert',
      'leben': {
        ...leben(),
        'laeden': {'an': false, 'preis_prozent': 100},
        'sammlung': ['bomber_lila'],
      },
    });
    expect(
      [z.laedenAn, z.sammlung],
      [
        false,
        ['bomber_lila'],
      ],
    );
    z.anwenden(laedenAntwort());
    expect(z.laedenAn, true);
    expect(z.ladenOrte.length, 3);
    expect(z.waren['bomber_lila']!['name'], 'Bomberjacke Lila');
    z.leise[7] = 'laeden_holen';
    z.anwenden({
      'typ': 'fehler',
      'code': 'verboten',
      'text': 'Nicht erlaubt',
      'anfrage_id': 7,
    });
    expect(z.fehler, '');
    expect(z.fehlerZu['laeden_holen'], 'Nicht erlaubt');
    z.anwenden({
      'typ': 'fehler',
      'code': 'laden',
      'text': 'Zu',
      'anfrage_id': 8,
    });
    expect(z.fehler, 'Zu');
  });

  testWidgets('navi: shops nearest first, filter, goal and goods', (t) async {
    final (ersatz, nivos) = await starten(t);
    await imNavi(t, ersatz);
    final id = holen(ersatz)['anfrage_id'];
    ersatz.nachricht(laedenAntwort(anfrageId: id as int));
    await ruhig(t);
    await t.tap(find.byKey(const Key('navi_laeden')));
    await t.pumpAndSettle();
    final namen = [
      for (final e in t.widgetList<ListTile>(
        find.descendant(
          of: find.byKey(const Key('laeden_liste')),
          matching: find.byType(ListTile),
        ),
      ))
        ((e.title as Text).data),
    ];
    expect(namen, ['Automat', 'Ramen-Bar', 'Modeladen']);
    expect(find.text('geöffnet · rund um die Uhr · 0.0 km'), findsOneWidget);
    expect(find.text('geschlossen · 10:00–00:00 · 0.3 km'), findsOneWidget);

    await t.tap(find.byKey(const Key('laeden_filter_kleidung')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('laden_ramen@12_-40')), findsNothing);
    await t.tap(find.byKey(const Key('laden_info_kleidung@200_200')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('laden_detail')), findsOneWidget);
    expect(find.text('Bomberjacke Lila'), findsOneWidget);
    expect(find.text('144 Gelt'), findsOneWidget);
    expect(find.text('ab Ansehen 40'), findsOneWidget);
    expect(find.textContaining('Preise 120 %'), findsOneWidget);
    await t.tap(find.byKey(const Key('laden_zurueck')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('laden_kleidung@200_200')));
    await t.pumpAndSettle();
    final m = ersatz.gesendet.last;
    expect(
      [m['typ'], m['x'], m['z'], m['name']],
      ['navi_ziel', 200.0, 200.0, 'Modeladen'],
    );
    expect(find.byKey(const Key('laeden_liste')), findsNothing);
    await beenden(t, nivos);
  });

  testWidgets('navi: bars, clubs and dive shops have their own filter', (
    t,
  ) async {
    final (ersatz, nivos) = await starten(t);
    await imNavi(t, ersatz);
    final antwort = laedenAntwort(
      anfrageId: holen(ersatz)['anfrage_id'] as int,
    );
    final laeden = antwort['laeden'] as Map<String, dynamic>;
    final orte = [...laeden['orte'] as List];
    laeden['orte'] = [
      ...orte,
      for (final art in ['bar', 'club', 'tauchen'])
        {...orte[0] as Map<String, dynamic>, 'id': '$art@1_1', 'art': art},
    ];
    ersatz.nachricht(antwort);
    await ruhig(t);
    await t.tap(find.byKey(const Key('navi_laeden')));
    await t.pumpAndSettle();
    for (final art in ['bar', 'club', 'tauchen']) {
      final filter = find.byKey(Key('laeden_filter_$art'));
      await t.ensureVisible(filter);
      await t.tap(filter);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('laden_ramen@12_-40')), findsNothing);
      expect(ladenSymbol(art), isNot(Icons.storefront));
    }
    await beenden(t, nivos);
  });

  testWidgets('navi: shops closed by the admin', (t) async {
    final (ersatz, nivos) = await starten(t);
    await imNavi(t, ersatz);
    ersatz.nachricht(laedenAntwort(an: false));
    await ruhig(t);
    expect(find.byKey(const Key('navi_laeden')), findsNothing);
    ersatz.nachricht({
      'typ': 'leben_geaendert',
      'leben': {
        ...leben(),
        'fahrzeuge': [eauto()],
        'laeden': {'an': true, 'preis_prozent': 100},
      },
    });
    ersatz.nachricht(laedenAntwort(an: false));
    await ruhig(t);
    expect(find.byKey(const Key('navi_laeden')), findsNothing);
    await beenden(t, nivos);
  });

  testWidgets('navi on an older server: no error, no shop button', (t) async {
    final (ersatz, nivos) = await starten(t);
    await imNavi(t, ersatz);
    ersatz.nachricht({
      'typ': 'fehler',
      'code': 'verboten',
      'text': 'Das darf die App nicht',
      'anfrage_id': holen(ersatz)['anfrage_id'],
    });
    await ruhig(t);
    expect(find.text('Das darf die App nicht'), findsNothing);
    expect(find.byKey(const Key('navi_laeden')), findsNothing);
    expect(find.byKey(const Key('navi_karte')), findsOneWidget);
    await beenden(t, nivos);
  });

  testWidgets('inventory: bought goods by name and the collection', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitApps(ersatz);
    ersatz.nachricht({
      'typ': 'leben_geaendert',
      'leben': {
        ...leben(),
        'inventar': [
          {'id': 'ramen', 'anzahl': 2.0, 'name': 'Ramen-Schale', 'preis': 4},
        ],
        'sammlung': ['bomber_lila', 'platte_x'],
      },
    });
    await ruhig(t);
    await oeffnen(t, 'inventar');
    expect(find.text('Ramen-Schale'), findsOneWidget);
    expect(find.byKey(const Key('sammlung')), findsOneWidget);
    expect(find.text('Bomber lila'), findsOneWidget);
    expect(ersatz.typen().last, 'laeden_holen');
    ersatz.nachricht(laedenAntwort(anfrageId: holen(ersatz)['anfrage_id']));
    await ruhig(t);
    expect(find.text('Bomberjacke Lila'), findsOneWidget);
    expect(find.text('Platte x'), findsOneWidget);
    await beenden(t, nivos);
  });
}
