import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/apps/haustier.dart';
import 'package:nivos/kern/zustand.dart';

import 'app_test.dart' show beenden, oeffnen, ruhig, starten;
import 'hilfe/ersatz.dart';

/// A pet as `haustier_stand` carries it (messages.schema.json `haustier`).
Map<String, dynamic> tier({
  String id = 't1',
  String art = 'hund',
  String name = 'Bello',
  String aufenthalt = 'daheim',
  double hunger = 40,
  double zuneigung = 70,
  String laune = 'zufrieden',
  List<String> aktionen = const ['umbenennen', 'fuettern', 'aufenthalt'],
  List<String> futter = const ['tierfutter', 'leckerli'],
}) => {
  'id': id,
  'art': art,
  'art_name': {'hund': 'Hund', 'katze': 'Katze', 'esel': 'Esel'}[art] ?? art,
  'name': name,
  'fell': 'Ingwer',
  'aufenthalt': aufenthalt,
  'wohnt_in_wohnung': art != 'esel',
  'mitnahme': art == 'maus' ? 'schulter' : 'leine',
  'hunger': hunger,
  'zuneigung': zuneigung,
  'laune': laune,
  'hunger_pro_stunde': 8.3,
  'zuneigung_pro_stunde': aufenthalt == 'daheim' ? -2.1 : 0.0,
  'seit': 1800000000,
  'aktionen': aktionen,
  'futter': futter,
};

Map<String, dynamic> haustierStand(
  List<Map<String, dynamic>> liste, {
  int? zeit,
  int anfrageId = 3,
}) => {
  'typ': 'haustier_stand',
  'spieler_id': 'k1',
  'anfrage_id': anfrageId,
  'tiere': {
    'zeit': zeit ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
    'liste': liste,
    'max': 3,
    'vorrat': {'tierfutter': 2, 'leckerli': 0},
  },
};

void mitHaustierApp(Ersatz ersatz) => ersatz.nachricht({
  'typ': 'handy_geaendert',
  'handy': handy({
    'installiert': ['einstellungen', 'status', 'store', 'haustier'],
  }),
});

void main() {
  test('needs count on from zeit with the rates, within 0–100', () {
    final t = {...tier(hunger: 40, zuneigung: 70), 'zeit': 1000};
    final zwei = DateTime.fromMillisecondsSinceEpoch((1000 + 7200) * 1000);
    expect(tierWert(t, 'hunger', zwei), closeTo(56.6, 0.01));
    expect(tierWert(t, 'zuneigung', zwei), closeTo(65.8, 0.01));
    final spaeter = DateTime.fromMillisecondsSinceEpoch((1000 + 36000) * 1000);
    expect(tierWert(t, 'hunger', spaeter), 100);
    final lange = DateTime.fromMillisecondsSinceEpoch(1000 * 1000 * 1000);
    expect(tierWert(t, 'zuneigung', lange), 0);
    // A clock behind the server's never counts backwards.
    final frueher = DateTime.fromMillisecondsSinceEpoch(0);
    expect(tierWert(t, 'hunger', frueher), 40);
  });

  test('pets from the stored section until haustier_stand arrives', () {
    final z = Zustand();
    expect(z.tierListe, isEmpty);
    z.anwenden({
      'typ': 'zustand',
      'zustand': {
        'profil': {'name': 'Anna'},
        'tiere': {
          'liste': [
            {
              'id': 't1',
              'art': 'esel',
              'name': 'Grauchen',
              'fell': 0,
              'ort': 'daheim',
              'hunger': 12.0,
              'zuneigung': 80.0,
              'stand': 1800000000,
              'seit': 1800000000,
            },
          ],
          'naechste': 2,
        },
      },
    });
    final roh = z.tierListe.single;
    expect(
      [roh['name'], roh['aufenthalt'], roh['zeit']],
      ['Grauchen', 'daheim', 1800000000],
    );
    expect(roh['aktionen'], isEmpty);
    expect(roh['wohnt_in_wohnung'], false);
    z.anwenden(haustierStand([tier()], zeit: 1800003600));
    expect(z.tierListe.single['name'], 'Bello');
    expect(z.tierListe.single['zeit'], 1800003600);
    // A later full snapshot keeps the app's form.
    z.anwenden({
      'typ': 'zustand',
      'zustand': {
        'tiere': {'liste': [], 'naechste': 2},
      },
    });
    expect(z.tierListe.single['name'], 'Bello');
  });

  testWidgets('empty: hint to adopt in the game', (t) async {
    final (ersatz, nivos) = await starten(t);
    mitHaustierApp(ersatz);
    await ruhig(t);
    await oeffnen(t, 'haustier');
    expect(ersatz.typen().last, 'haustier_holen');
    expect(find.byKey(const Key('tier_leer')), findsOneWidget);
    expect(find.textContaining('Tierbedarf-Laden'), findsOneWidget);
    await beenden(t, nivos);
  });

  testWidgets('pets: mood, bars, feed, take along, rename', (t) async {
    final (ersatz, nivos) = await starten(t);
    mitHaustierApp(ersatz);
    await ruhig(t);
    await oeffnen(t, 'haustier');
    ersatz.nachricht(
      haustierStand([
        tier(),
        tier(
          id: 't2',
          art: 'katze',
          name: 'Mia',
          aufenthalt: 'dabei',
          laune: 'traurig',
          aktionen: ['umbenennen', 'aufenthalt'],
          futter: [],
        ),
      ]),
    );
    await ruhig(t);
    expect(find.text('Bello'), findsOneWidget);
    expect(find.text('Mia'), findsOneWidget);
    expect(find.text('2 / 3 Tiere'), findsOneWidget);
    expect(find.byKey(const Key('tier_vorrat')), findsOneWidget);
    expect(find.text('traurig'), findsOneWidget);
    expect(find.text('Hund · Ingwer · daheim'), findsOneWidget);
    expect(find.text('Katze · Ingwer · dabei · an der Leine'), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('tier_hunger_t1_wert'))).data,
      '40',
    );
    final balken = t.widget<LinearProgressIndicator>(
      find.byKey(const Key('tier_zuneigung_t1')),
    );
    expect(balken.value, closeTo(0.7, 0.01));
    // Mia may not be fed now: no button.
    expect(find.byKey(const Key('tier_fuettern_t2')), findsNothing);

    await t.tap(find.byKey(const Key('tier_fuettern_t1')));
    await t.pumpAndSettle();
    expect(find.text('Tierfutter (2)'), findsOneWidget);
    await t.tap(find.byKey(const Key('futter_leckerli')));
    await t.pumpAndSettle();
    var m = ersatz.gesendet.last;
    expect(
      [m['typ'], m['tier'], m['aktion'], m['wert']],
      ['haustier_aendern', 't1', 'fuettern', 'leckerli'],
    );

    await t.tap(find.byKey(const Key('tier_aufenthalt_t2')));
    m = ersatz.gesendet.last;
    expect([m['tier'], m['aktion'], m['wert']], ['t2', 'aufenthalt', 'daheim']);
    await t.tap(find.byKey(const Key('tier_aufenthalt_t1')));
    expect(ersatz.gesendet.last['wert'], 'dabei');

    await t.tap(find.byKey(const Key('tier_umbenennen_t1')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('tier_name')), ' Rex ');
    await t.tap(find.byKey(const Key('tier_name_ok')));
    await t.pumpAndSettle();
    m = ersatz.gesendet.last;
    expect([m['aktion'], m['wert']], ['umbenennen', 'Rex']);

    ersatz.nachricht({
      'typ': 'fehler',
      'code': 'tier',
      'text': 'Für einen Hund brauchst du eine Leine',
      'anfrage_id': m['anfrage_id'],
    });
    await ruhig(t);
    expect(find.text('Für einen Hund brauchst du eine Leine'), findsOneWidget);
    await beenden(t, nivos);
  });
}
