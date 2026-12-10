import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/os/anordnung.dart';

import 'app_test.dart' show beenden, oeffnen, ruhig, starten;
import 'hilfe/ersatz.dart';

const da = [
  'einstellungen',
  'status',
  'kontakte',
  'nachrichten',
  'kamera',
  'jobs',
];

/// The layout sent last.
List<Object?> gesendeteAnordnung(Ersatz e) =>
    e.gesendet.lastWhere(
          (m) => m['typ'] == 'handy_aendern',
        )['aenderung']['anordnung']
        as List<Object?>;

/// Lets page transitions finish.
Future<void> weiter(WidgetTester t) =>
    t.pump(const Duration(milliseconds: 400));

void main() {
  test('an old plain app order gets the default dock and widgets', () {
    final a = Anordnung.aus(['jobs', 'kontakte'], da);
    expect(a.dock, ['kontakte', 'nachrichten', 'kamera', 'einstellungen']);
    expect(a.start, [...standardWidgets, 'jobs', 'status']);
  });

  test('stored layout round trip; unknown and removed apps drop out', () {
    final a = Anordnung.aus([
      'w.post',
      'jobs',
      'rechner',
      'w.foo',
      dockMarke,
      'status',
      'store',
    ], da);
    expect(a.start, [
      'w.post',
      'jobs',
      'einstellungen',
      'kontakte',
      'nachrichten',
      'kamera',
    ]);
    expect(a.dock, ['status']);
    expect(Anordnung.aus(a.kodieren(), da).kodieren(), a.kodieren());
  });

  test(
    'moving: into a free dock, swapping with a full dock, widgets stay out',
    () {
      final a = Anordnung(['w.geld', 'jobs', 'status'], ['kontakte']);
      a.schieben('jobs', 'kontakte');
      expect(a.dock, ['jobs', 'kontakte']);
      a.schieben('w.geld', 'jobs');
      expect(a.dock, ['jobs', 'kontakte']);
      final voll = Anordnung(['status'], ['a', 'b', 'c', 'd']);
      voll.schieben('status', 'b');
      expect(
        [voll.start, voll.dock],
        [
          ['b'],
          ['a', 'status', 'c', 'd'],
        ],
      );
      voll.schieben('b', 'b');
      voll.ansEnde('a', insDock: false);
      expect(
        [voll.start, voll.dock],
        [
          ['b', 'a'],
          ['status', 'c', 'd'],
        ],
      );
    },
  );

  test('grid places: wide widgets take a row, icons fill gaps', () {
    final a = Anordnung([
      'jobs',
      'w.uhr',
      'w.geld',
      'status',
      'store',
      'kamera',
    ], []);
    expect(a.plaetze(), [(0, 0), (0, 1), (0, 2), (1, 0), (2, 0), (3, 0)]);
  });

  testWidgets('drag an icon onto another and remove a widget', (t) async {
    final (ersatz, nivos) = await starten(t);
    expect(find.byKey(const Key('widget_w.uhr')), findsOneWidget);
    final von = t.getCenter(find.byKey(const Key('app_jobs')));
    final nach = t.getCenter(find.byKey(const Key('app_status')));
    final g = await t.startGesture(von);
    await t.pump(const Duration(milliseconds: 700));
    await g.moveTo(nach);
    await t.pump(const Duration(milliseconds: 300));
    await g.up();
    await ruhig(t);
    final gesendet = gesendeteAnordnung(ersatz);
    expect(gesendet.indexOf('jobs') < gesendet.indexOf('status'), true);
    expect(gesendet, contains(dockMarke));
    await t.tap(find.byKey(const Key('weg_w.geld')));
    await ruhig(t);
    expect(
      ersatz.gesendet.last['aenderung']['anordnung'],
      isNot(contains('w.geld')),
    );
    await t.tap(find.byKey(const Key('fertig')));
    await ruhig(t);
    expect(find.byKey(const Key('fertig')), findsNothing);
    await beenden(t, nivos);
  });

  testWidgets('settings: sub-pages and uninstalling an app', (t) async {
    final (ersatz, nivos) = await starten(t);
    await oeffnen(t, 'einstellungen');
    await t.tap(find.byKey(const Key('seite_apps')));
    await weiter(t);
    await t.tap(find.byKey(const Key('app_seite_einstellungen')));
    await weiter(t);
    expect(find.byKey(const Key('deinstallieren')), findsNothing);
    await t.tap(find.byKey(const Key('einstellungen_zurueck')));
    await weiter(t);
    await t.scrollUntilVisible(find.byKey(const Key('app_seite_rechner')), 100);
    await t.tap(find.byKey(const Key('app_seite_rechner')));
    await weiter(t);
    await t.tap(find.byKey(const Key('deinstallieren')));
    await weiter(t);
    await t.tap(find.byKey(const Key('deinstallieren_ja')));
    await weiter(t);
    expect(ersatz.gesendet.last['typ'], 'app_aendern');
    expect(ersatz.gesendet.last['app'], 'rechner');
    expect(ersatz.gesendet.last['installieren'], 0);
    expect(find.byKey(const Key('einstellungen_apps')), findsOneWidget);
    await beenden(t, nivos);
  });
}
