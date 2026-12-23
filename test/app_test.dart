import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/app.dart';
import 'package:nivos/apps/extras.dart';
import 'package:nivos/apps/gesicht.dart';
import 'package:nivos/kern/anmeldung.dart';
import 'package:nivos/kern/nivos.dart';
import 'package:nivos/kern/tresor.dart';
import 'package:nivos/kern/zustand.dart';

import 'hilfe/ersatz.dart';

Future<void> ruhig(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 20));
  }
}

/// The app logged in, unlocked and filled by the fake server.
Future<(Ersatz, Nivos)> starten(WidgetTester t) async {
  t.view.physicalSize = const Size(420, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final ersatz = Ersatz();
  final nivos = Nivos(ersatz, MerkTresor());
  await t.pumpWidget(NivosApp(nivos: nivos, mimik: KeineMimik()));
  await ruhig(t);
  await t.tap(find.byKey(const Key('ohne_code')));
  await t.pumpAndSettle();
  await t.enterText(find.byKey(const Key('code')), ' NIVO-2345-6789 ');
  await t.tap(find.byKey(const Key('verbinden')));
  await ruhig(t);
  ersatz.offen();
  begruessung().forEach(ersatz.nachricht);
  await ruhig(t);
  await t.tap(find.byKey(const Key('sperre')));
  await ruhig(t);
  return (ersatz, nivos);
}

Future<void> oeffnen(WidgetTester t, String app) async {
  await t.tap(find.byKey(Key('app_$app')));
  await ruhig(t);
}

/// Timers end with the widget tree.
Future<void> beenden(WidgetTester t, Nivos n) async {
  await t.pumpWidget(const SizedBox());
  n.dispose();
}

void main() {
  test('state follows the server messages', () {
    final z = Zustand();
    begruessung().forEach(z.anwenden);
    expect([z.name, z.bar, z.ansehen, z.ungelesen('k2')], ['Anna', 200, 21, 1]);
    expect(z.spielMinute(DateTime.now()), 21 * 60 + 90);
    z.anwenden({'typ': 'geld_geaendert', 'bar': 248, 'konto': 0});
    z.anwenden({
      'typ': 'leben_geaendert',
      'leben': leben(schicht: {'name': 'Pommesbude', 'ende': 100.0}),
    });
    expect(z.schicht(DateTime.fromMillisecondsSinceEpoch(35000)), (
      'Pommesbude',
      65,
    ));
    expect(z.geraet, 'Tastenhandy · #3a3f4b');
    expect(z.anwenden({'typ': 'pong'}), false);
  });

  test('coordinator answers', () {
    expect(tokenAus(200, '{"token":"abc"}'), 'abc');
    expect(anmeldungAus(200, '{"token":"a","geraet_token":"g"}'), (
      token: 'a',
      geraetToken: 'g',
    ));
    expect(anmeldungAus(200, '{"token":"a"}').geraetToken, '');
    expect(
      () => tokenAus(401, '{"text":"Passwort falsch"}'),
      throwsA(isA<AnmeldeFehler>().having((e) => e.abgelehnt, 'weg', true)),
    );
    expect(
      () => tokenAus(502, '<html>'),
      throwsA(isA<AnmeldeFehler>().having((e) => e.abgelehnt, 'weg', false)),
    );
  });

  test('reconnect waits longer each time, up to a minute', () {
    expect(
      [for (var i = 0; i < 8; i++) wartezeit(i).inSeconds],
      [1, 2, 4, 8, 16, 32, 60, 60],
    );
  });

  test('faces map to the monitor expressions', () {
    expect(ausdruck(const Mimik()), 'neutral');
    expect(ausdruck(const Mimik(laecheln: 0.9)), 'froh');
    expect(ausdruck(const Mimik(augeLinks: 0.1)), 'zwinkern');
    expect(ausdruck(const Mimik(augeLinks: 0.1, augeRechts: 0.1)), 'augen_zu');
    expect(ausdruck(const Mimik(mund: 0.8)), 'ueberrascht');
    expect(zellen, contains(ausdruck(const Mimik(neigung: 30))));
    expect(rechnen('2+3×4'), 20);
    expect(rechnen('1÷0'), null);
  });

  testWidgets('the connection comes back by itself', (t) async {
    final (ersatz, nivos) = await starten(t);
    ersatz.ereignisse.add({'art': 'zu', 'grund': 'Verbindung verloren'});
    await ruhig(t);
    expect(find.byKey(const Key('offline')), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await ruhig(t);
    expect(ersatz.verbunden, 2);
    ersatz.offen();
    await ruhig(t);
    expect(find.byKey(const Key('offline')), findsNothing);
    await beenden(t, nivos);
  });

  testWidgets('the login is saved, renewed and deleted', (t) async {
    final tresor = MerkTresor();
    final ersatz = Ersatz();
    await tresor.schreiben('sitzung', {
      'code': 'NIVO-X',
      'token': 'alt',
      'geraetToken': 'geraet',
    });
    final nivos = Nivos(ersatz, tresor);
    await t.pumpWidget(NivosApp(nivos: nivos, mimik: KeineMimik()));
    await ruhig(t);
    expect([ersatz.erneuert, ersatz.verbunden], [1, 1]);
    expect(tresor.faecher['sitzung']!['token'], 'neu1');
    ersatz.offen();
    await t.pump(erneuerTakt);
    await ruhig(t);
    expect(tresor.faecher['sitzung']!['token'], 'neu2');
    expect(tresor.faecher['sitzung']!['geraetToken'], 'geraet');
    ersatz.ablehnen = AnmeldeFehler('Token ungültig', 401);
    await t.pump(erneuerTakt);
    await ruhig(t);
    expect(tresor.faecher.containsKey('sitzung'), false);
    expect(ersatz.vergessene, ['geraet'], reason: 'ended at the coordinator');
    expect(find.byKey(const Key('scannen')), findsOneWidget);
    await beenden(t, nivos);
  });

  testWidgets('the app says when it is in the foreground', (t) async {
    final (ersatz, nivos) = await starten(t);
    List<Object?> offen() => [
      for (final m in ersatz.gesendet)
        if (m['typ'] == 'handy_status') m['offen'],
    ];
    ersatz.gesendet.clear();
    await t.pump(statusTakt);
    expect(offen(), [1]);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump(statusTakt);
    expect(offen(), [1, 0]);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await ruhig(t);
    expect(offen(), [1, 0, 1]);
    // Leaving the foreground locks the phone.
    expect(find.byKey(const Key('sperre')), findsOneWidget);
    await beenden(t, nivos);
  });

  testWidgets('home, notification centre and lock', (t) async {
    final (ersatz, nivos) = await starten(t);
    expect(find.byKey(const Key('start')), findsOneWidget);
    expect(find.byKey(const Key('app_wuerfel')), findsNothing);
    ersatz.nachricht({
      'typ': 'nachricht_neu',
      'nachricht': {
        'id': 2.0,
        'mit': 'k2',
        'von': 'k2',
        'name': 'Ben',
        'text': 'Hallo!',
      },
    });
    await ruhig(t);
    expect(find.byKey(const Key('banner')), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.tap(find.byKey(const Key('statusleiste')));
    await ruhig(t);
    expect(find.text('Hallo!'), findsOneWidget);
    await t.tap(find.byKey(const Key('schnell_sperren')));
    await ruhig(t);
    expect(find.byKey(const Key('spielzeit')), findsOneWidget);
    await beenden(t, nivos);
  });

  testWidgets('muted apps and quiet hours', (t) async {
    final (ersatz, nivos) = await starten(t);
    void geld() =>
        ersatz.nachricht({'typ': 'geld_geaendert', 'betrag': 5, 'bar': 205});
    ersatz.nachricht({
      'typ': 'handy_geaendert',
      'handy': handy({
        'benachrichtigungen': {'status': false},
      }),
    });
    geld();
    await ruhig(t);
    expect(nivos.meldungen, isEmpty);
    ersatz.nachricht({
      'typ': 'handy_geaendert',
      'handy': handy({
        'ruhezeiten': {'an': true, 'von': 0, 'bis': 1439},
      }),
    });
    geld();
    await ruhig(t);
    expect(nivos.meldungen.length, 1);
    expect(find.byKey(const Key('banner')), findsNothing);
    await beenden(t, nivos);
  });

  testWidgets('settings send changes and take effect', (t) async {
    final (ersatz, nivos) = await starten(t);
    await oeffnen(t, 'einstellungen');
    await t.tap(find.byKey(const Key('seite_darstellung')));
    for (final ms in [16, 400, 16, 16]) {
      await t.pump(Duration(milliseconds: ms));
    }
    await t.tap(find.byKey(const Key('modus_hell')));
    expect(ersatz.gesendet.last['aenderung'], {'modus': 'hell'});
    ersatz.nachricht({
      'typ': 'handy_geaendert',
      'handy': handy({
        'modus': 'hell',
        'sprache': 'en',
        'schrift': 'gross',
        'akzent': '#ff2fd0',
      }),
    });
    await t.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Appearance'), findsOneWidget);
    final k = t.element(find.byKey(const Key('einstellungen_darstellung')));
    expect(Theme.of(k).brightness, Brightness.light);
    expect(Theme.of(k).colorScheme.primary, const Color(0xffff2fd0));
    expect(MediaQuery.of(k).textScaler.scale(10), 12.5);
    await beenden(t, nivos);
  });

  testWidgets('store, messages, contacts, status and jobs', (t) async {
    final (ersatz, nivos) = await starten(t);
    Future<void> zurueck() async {
      await t.tap(find.byKey(const Key('zurueck')));
      await ruhig(t);
    }

    await oeffnen(t, 'store');
    await t.tap(find.byKey(const Key('store_wuerfel')));
    expect(ersatz.gesendet.last['app'], 'wuerfel');
    expect(ersatz.gesendet.last['installieren'], 1);
    await zurueck();
    await oeffnen(t, 'nachrichten');
    await t.tap(find.byKey(const Key('chat_k2')));
    await ruhig(t);
    expect(ersatz.typen(), contains('post_gelesen'));
    await t.enterText(find.byKey(const Key('text')), 'Bin gleich da');
    await t.tap(find.byKey(const Key('senden')));
    expect(ersatz.gesendet.last['an'], 'k2');
    await zurueck();
    await oeffnen(t, 'kontakte');
    expect(find.text('Dr. Wolke'), findsOneWidget);
    expect(find.text('Eva Lang'), findsOneWidget);
    expect(find.textContaining('Bewohner · freundlich'), findsOneWidget);
    expect(find.byKey(const Key('weg_bew:7')), findsNothing);
    await t.tap(find.byKey(const Key('weg_k2')));
    expect(ersatz.gesendet.last['merken'], 0);
    await zurueck();
    await oeffnen(t, 'status');
    expect(find.text('200 Gelt bar · 50 Gelt Konto'), findsOneWidget);
    expect(find.text('1.5 km'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('inventar_pommes')), 200);
    expect(find.text('Pommes-Tüte'), findsOneWidget);
    expect(find.text('× 3'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Hülle karo'), 200);
    await t.tap(find.text('Hülle karo'));
    expect(ersatz.gesendet.last['huelle'], 'h1');
    await zurueck();
    await oeffnen(t, 'jobs');
    await t.tap(find.byKey(const Key('job_pommesbude')));
    expect(ersatz.gesendet.last['typ'], 'schicht_starten');
    await zurueck();
    await oeffnen(t, 'kamera');
    await t.tap(find.byKey(const Key('zelle_lachen')));
    await ruhig(t);
    await t.scrollUntilVisible(find.byKey(const Key('profilbild')), 200);
    await t.tap(find.byKey(const Key('profilbild')));
    expect(ersatz.gesendet.last['aenderung'], {'profilbild': 'lachen'});
    await beenden(t, nivos);
  });

  testWidgets('messages of residents and the market have no reply field', (
    t,
  ) async {
    final (ersatz, nivos) = await starten(t);
    for (final (i, mit) in ['bew:7', 'markt'].indexed) {
      ersatz.nachricht({
        'typ': 'nachricht_neu',
        'nachricht': {
          'id': 90 + i,
          'von': mit,
          'mit': mit,
          'name': 'Name $i',
          'text': 'Hallo',
        },
      });
    }
    await ruhig(t);
    await oeffnen(t, 'nachrichten');
    await t.tap(find.byKey(const Key('chat_bew:7')));
    await ruhig(t);
    expect(find.text('Hallo'), findsWidgets);
    expect(find.byKey(const Key('text')), findsNothing);
    await beenden(t, nivos);
  });
}
