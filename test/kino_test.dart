import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/apps/kino.dart';
import 'package:nivos/kern/geteilt.dart';
import 'package:nivos/kern/zustand.dart';

import 'app_test.dart' show beenden, oeffnen, ruhig, starten;
import 'hilfe/ersatz.dart';

Map<String, dynamic> film(int nummer, {int dauer = 200000}) => {
  'nummer': nummer,
  'video': 'aqz-KE-bpKQ',
  'titel': 'Film $nummer',
  'dauer_ms': dauer,
  'von': 'Anna',
};

/// A hall as `kino_stand` carries it (messages.schema.json `kino`).
Map<String, dynamic> saal({
  bool laeuft = true,
  bool darf = true,
  bool privat = false,
  int liste = 0,
}) => {
  'typ': 'kino_stand',
  'spieler_id': 'k1',
  'kino': {
    'gebaeude': 'freizeit/xxl_kino@300,-80',
    'saal': 'saal_1_max',
    'film': film(1),
    'position_ms': 60000,
    'laeuft': laeuft,
    'liste': [for (var i = 0; i < liste; i++) film(i + 2)],
    'leute': [
      {'id': 'k1', 'name': 'Anna'},
      {'id': 'k2', 'name': 'Ben'},
    ],
    'gastgeber': darf ? 'k1' : 'k2',
    'alle_steuern': false,
    'privat': privat,
    'darf_steuern': darf,
  },
};

void mitKino(Ersatz ersatz) => ersatz.nachricht({
  'typ': 'handy_geaendert',
  'handy': handy({
    'installiert': ['einstellungen', 'status', 'store', 'kino'],
  }),
});

void main() {
  test('finds the YouTube link in shared texts', () {
    String? link(String text) => GeteiltesVideo.aus(text)?.link;
    expect(
      link('https://youtu.be/aqz-KE-bpKQ?si=x'),
      'https://youtu.be/aqz-KE-bpKQ?si=x',
    );
    expect(
      link('Schau mal: https://www.youtube.com/watch?v=aqz-KE-bpKQ toll'),
      'https://www.youtube.com/watch?v=aqz-KE-bpKQ',
    );
    expect(link('m.youtube.com/shorts/aqz-KE-bpKQ'), isNotNull);
    expect(link('https://example.org/watch?v=aqz-KE-bpKQ'), isNull);
    expect(link(''), isNull);
    const url = 'https://youtu.be/aqz-KE-bpKQ';
    expect(
      GeteiltesVideo.aus(url, 'Watch "Big Buck Bunny" on YouTube')!.titel,
      'Big Buck Bunny',
    );
    expect(GeteiltesVideo.aus(url, 'Big Buck Bunny')!.titel, 'Big Buck Bunny');
  });

  test('the position runs on and stops at the end or on pause', () {
    final z = Zustand()..anwenden(saal());
    final seit = z.kinoEmpfangen!;
    expect(z.imKino, isTrue);
    expect(z.kinoPosition(seit.add(const Duration(seconds: 5))), 65000);
    expect(z.kinoPosition(seit.add(const Duration(hours: 1))), 200000);
    z.anwenden(saal(laeuft: false));
    expect(z.kinoPosition(seit.add(const Duration(hours: 1))), 60000);
    z.anwenden({'typ': 'kino_stand', 'spieler_id': 'k1', 'kino': {}});
    expect(z.imKino, isFalse);
    expect(filmZeit(65000), '1:05');
    expect(filmZeit(3725000), '1:02:05');
  });

  testWidgets('a shared video opens the app and goes to the hall', (t) async {
    final (ersatz, nivos) = await starten(t);
    mitKino(ersatz);
    await ruhig(t);
    expect(nivos.teilen('kein Link'), isFalse);
    expect(nivos.teilen('https://youtu.be/aqz-KE-bpKQ', 'Titel'), isTrue);
    await ruhig(t);
    expect(find.byKey(const Key('kino_draussen')), findsOneWidget);
    final jetzt = find.byKey(const Key('kino_jetzt'));
    expect(t.widget<FilledButton>(jetzt).onPressed, isNull);
    // The video waits until the character sits in a hall.
    ersatz.nachricht(saal());
    await ruhig(t);
    await t.tap(jetzt);
    expect(ersatz.gesendet.last['aenderung'], {
      'aktion': 'teilen',
      'link': 'https://youtu.be/aqz-KE-bpKQ',
      'titel': 'Titel',
      'jetzt': true,
    });
    await ruhig(t);
    expect(find.byKey(const Key('kino_geteilt')), findsNothing);
    await beenden(t, nivos);
  });

  testWidgets('play, pause, jump and the playlist', (t) async {
    final (ersatz, nivos) = await starten(t);
    mitKino(ersatz);
    ersatz.nachricht(saal(laeuft: false, liste: 2));
    await ruhig(t);
    await oeffnen(t, 'kino');
    expect(ersatz.typen(), contains('kino_holen'));
    Map<String, dynamic> letzte() =>
        Zustand.karte(ersatz.gesendet.last['aenderung']);
    Future<void> tippen(String key) async {
      if (find.byKey(Key(key)).evaluate().isEmpty) {
        await t.drag(find.byType(ListView).first, const Offset(0, -600));
        await ruhig(t);
      }
      await t.ensureVisible(find.byKey(Key(key)));
      await t.tap(find.byKey(Key(key)));
      await ruhig(t);
    }

    await tippen('kino_spielen');
    expect(letzte(), {'aktion': 'spielen'});
    await tippen('kino_vor');
    expect(letzte(), {'aktion': 'springen', 'position_ms': 70000});
    await tippen('kino_weiter');
    expect(letzte(), {'aktion': 'weiter'});
    await tippen('kino_weg_3');
    expect(letzte(), {'aktion': 'liste_entfernen', 'nummer': 3});
    final griff = find.descendant(
      of: find.byKey(const Key('kino_eintrag_2')),
      matching: find.byIcon(Icons.drag_handle),
    );
    await t.timedDrag(griff, const Offset(0, 110), const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(letzte(), {'aktion': 'liste_verschieben', 'nummer': 2, 'nach': 1});
    await tippen('kino_alle');
    expect(letzte(), {'aktion': 'rechte', 'alle': true});
    await tippen('kino_gastgeber_k2');
    expect(letzte(), {'aktion': 'gastgeber', 'spieler': 'k2'});
    await t.drag(find.byType(ListView).first, const Offset(0, 2000));
    await ruhig(t);
    ersatz.nachricht(saal());
    await ruhig(t);
    await tippen('kino_spielen');
    expect(letzte(), {'aktion': 'pause'});
    await beenden(t, nivos);
  });

  testWidgets('guests without rights only watch', (t) async {
    final (ersatz, nivos) = await starten(t);
    mitKino(ersatz);
    ersatz.nachricht(saal(darf: false, liste: 1));
    await ruhig(t);
    await oeffnen(t, 'kino');
    final spielen = find.byKey(const Key('kino_spielen'));
    expect(t.widget<IconButton>(spielen).onPressed, isNull);
    expect(find.byKey(const Key('kino_alle')), findsNothing);
    await beenden(t, nivos);
  });

  testWidgets('a server without a cinema says so', (t) async {
    final (ersatz, nivos) = await starten(t);
    ersatz.nachricht({
      'typ': 'handy_geaendert',
      'handy': handy({
        'installiert': ['einstellungen', 'status', 'store'],
      }),
    });
    await ruhig(t);
    nivos.teilen('https://youtu.be/aqz-KE-bpKQ');
    await ruhig(t);
    expect(find.byKey(const Key('banner')), findsOneWidget);
    expect(find.text('Dieser Server hat kein Kino.'), findsOneWidget);
    expect(nivos.geteilt, isNull);
    // The banner's timer.
    await t.pump(const Duration(seconds: 5));
    await beenden(t, nivos);
  });
}
