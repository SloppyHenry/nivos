// Real app against a local server; run through tools/e2e.sh, which starts a shift on a PC
// client when this test says it is ready.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nivos/app.dart';
import 'package:nivos/apps/gesicht.dart';
import 'package:nivos/kern/anmeldung.dart';
import 'package:nivos/kern/leitung.dart';
import 'package:nivos/kern/nivos.dart';
import 'package:nivos/kern/tresor.dart';
import 'package:nivos/src/rust/frb_generated.dart';

const code = String.fromEnvironment('E2E_CODE');
const name = String.fromEnvironment('E2E_NAME');
const passwort = String.fromEnvironment('E2E_PASSWORT');

Future<void> warte(
  WidgetTester tester,
  String was,
  bool Function() fertig,
) async {
  final ende = DateTime.now().add(const Duration(seconds: 150));
  while (!fertig()) {
    if (DateTime.now().isAfter(ende)) {
      final texte = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .toList();
      fail('Timeout: $was; shown: $texte');
    }
    await tester.pump(const Duration(milliseconds: 200));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

bool da(String key) => find.byKey(Key(key)).evaluate().isNotEmpty;

String text(WidgetTester tester, String key) =>
    da(key) ? tester.widget<Text>(find.byKey(Key(key))).data! : '';

Future<void> tippen(WidgetTester tester, String key) async {
  await warte(tester, key, () => da(key));
  await tester.tap(find.byKey(Key(key)));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login, live shift from the PC, store purchase', (tester) async {
    await RustLib.init();
    final bild = GlobalKey();
    final nivos = Nivos(RustLeitung(), MerkTresor());
    await tester.pumpWidget(
      RepaintBoundary(
        key: bild,
        child: NivosApp(nivos: nivos, mimik: KeineMimik()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byKey(const Key('code')), code);
    await tester.enterText(find.byKey(const Key('name')), name);
    await tester.enterText(find.byKey(const Key('passwort')), passwort);
    await tippen(tester, 'verbinden');
    await warte(tester, 'snapshot', () => nivos.zustand.angebot.isNotEmpty);
    await tippen(tester, 'sperre');
    // The device login: stored, buys tokens, and ends with the logout.
    final sitzung = nivos.sitzung!;
    expect(sitzung.geraetToken, isNotEmpty);
    expect(await RustLeitung().erneuern(sitzung), contains('.'));
    await tippen(tester, 'app_status');
    await warte(
      tester,
      'money',
      () => text(tester, 'geld').startsWith('200 Gelt'),
    );
    expect(text(tester, 'schicht'), 'Keine');
    debugPrint('E2E APP bereit');
    await warte(
      tester,
      'shift',
      () => text(tester, 'schicht').startsWith('Pommesbude noch'),
    );
    debugPrint('E2E APP sieht ${text(tester, 'schicht')}');

    final render =
        bild.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final png = await (await render.toImage()).toByteData(
      format: ui.ImageByteFormat.png,
    );
    // ignore: avoid_print
    print('E2E BILD ${base64Encode(png!.buffer.asUint8List())}');

    debugPrint('E2E APP will Ende');
    await warte(tester, 'end', () => text(tester, 'schicht') == 'Keine');
    debugPrint('E2E APP Ende: ${text(tester, 'geld')}');

    await tippen(tester, 'zurueck');
    await tippen(tester, 'app_store');
    await tippen(tester, 'store_wuerfel');
    await warte(
      tester,
      'purchase',
      () => nivos.zustand.installiert.contains('wuerfel'),
    );
    await warte(tester, 'booking', () => nivos.zustand.bar == 180);
    debugPrint('E2E APP Store: Würfel gekauft, ${nivos.zustand.bar} CR');

    await tippen(tester, 'zurueck');
    await tippen(tester, 'app_auftraege');
    nivos.anfragen('auftrag_einstellen', {
      'titel': 'Dach bauen',
      'text': 'rote Ziegel',
      'art': 'bauen',
      'lohn': 30,
      'tage': 2,
    });
    await warte(tester, 'order', () => nivos.zustand.markt.length == 1);
    // Pay into escrow plus the 2 CR posting fee, which is not refunded.
    await warte(tester, 'escrow', () => nivos.zustand.bar == 148);
    await warte(
      tester,
      'fee booking',
      () => nivos.zustand.buchungen.any((b) => b['art'] == 'marktgebuehr'),
    );
    final id = '${nivos.zustand.markt.first['id']}';
    await tippen(tester, 'reiter_2');
    await tippen(tester, 'zurueckziehen_$id');
    await warte(tester, 'withdrawn', () => nivos.zustand.markt.isEmpty);
    await warte(tester, 'refund', () => nivos.zustand.bar == 178);
    debugPrint(
      'E2E APP Auftrag $id eingestellt und zurückgezogen, ${nivos.zustand.bar} CR',
    );
    // Navigation over the dedicated server: the app sets a goal, gets the route with
    // turn-by-turn steps (the PC client must get the same route), then clears it.
    nivos.anfragen('stadtplan_holen');
    nivos.anfragen('ort_holen');
    await warte(tester, 'city plan', () => nivos.zustand.plan.isNotEmpty);
    await warte(tester, 'place', () => nivos.zustand.ort['x'] is num);
    final ort = nivos.zustand.ort;
    final ox = (ort['x'] as num).toDouble(), oz = (ort['z'] as num).toDouble();
    final kandidaten = <List<double>>[];
    for (final s in nivos.zustand.plan['strassen'] as List) {
      if ((s['k'] as num) > 3) continue;
      for (final q in s['p'] as List) {
        final x = (q[0] as num).toDouble(), z = (q[1] as num).toDouble();
        final d = (x - ox) * (x - ox) + (z - oz) * (z - oz);
        if (d > 150 * 150 && d < 500 * 500) kandidaten.add([x, z]);
      }
    }
    expect(kandidaten, isNotEmpty);
    for (final k in kandidaten.take(5)) {
      nivos.anfragen('navi_ziel', {'x': k[0], 'z': k[1], 'name': 'E2E Ziel'});
      final ende = DateTime.now().add(const Duration(seconds: 10));
      while (nivos.zustand.navi.isEmpty && DateTime.now().isBefore(ende)) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      if (nivos.zustand.navi.isNotEmpty) break;
    }
    final navi = nivos.zustand.navi;
    expect(navi['punkte'], isA<List>());
    expect((navi['schritte'] as List).last['art'], 'ziel');
    expect(navi['sekunden'], greaterThan(0));
    debugPrint(
      'E2E APP Navi ${navi['meter']} m, ${navi['sekunden']} s, '
      '${(navi['schritte'] as List).map((s) => s['art']).join(',')}',
    );
    await tippen(tester, 'zurueck');
    await tippen(tester, 'app_navi');
    await warte(tester, 'navi step', () => da('navi_schritt'));
    nivos.anfragen('navi_ziel', {'loeschen': 1});
    await warte(tester, 'route cleared', () => nivos.zustand.navi.isEmpty);
    debugPrint('E2E APP Navi gelöscht');
    await nivos.abmelden();
    await warte(tester, 'logout', () => nivos.sitzung == null);
    await Future<void>.delayed(const Duration(seconds: 1));
    await expectLater(
      RustLeitung().erneuern(sitzung),
      throwsA(isA<AnmeldeFehler>().having((f) => f.status, 'status', 401)),
    );
    debugPrint('E2E APP Geräte-Anmeldung beendet');
  });
}
