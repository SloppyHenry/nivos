import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/kern/musik_wiedergabe.dart';
import 'package:nivos/kern/zustand.dart';

import 'app_test.dart' show beenden, oeffnen, ruhig, starten;
import 'hilfe/ersatz.dart';

Map<String, dynamic> katalog() => {
  'typ': 'musik_katalog',
  'anfrage_id': 1,
  'katalog': {
    'version': 1,
    'basis_url': 'https://m.example/',
    'sender': [
      {
        'id': 'nachtschicht',
        'name': 'Nachtschicht FM',
        'genre': 'Lofi',
        'beschreibung': '',
        'farbe': '#ffb347',
        'titel': ['a1', 'a2'],
      },
      {
        'id': 'blaue_stunde',
        'name': 'Blaue Stunde',
        'genre': 'Jazz',
        'beschreibung': '',
        'farbe': '#4a7bff',
        'titel': ['b1'],
      },
    ],
    'titel': [
      for (final (id, name) in [
        ('a1', 'Erste'),
        ('a2', 'Zweite'),
        ('b1', 'Jazz'),
      ])
        {
          'id': id,
          'titel': name,
          'kuenstler': 'Kuenstlerin',
          'dauer_ms': 180000,
          'datei': 'x/$id.mp3',
          'lizenz': 'CC0',
          'quelle': 'https://q.example',
        },
    ],
  },
};

Map<String, dynamic> stand({
  String modus = 'radio',
  String sender = 'nachtschicht',
  String titel = 'a1',
  bool spielt = true,
  String ausgabe = 'pc',
  List<String> favoriten = const [],
}) => {
  'typ': 'musik_stand',
  'musik': {
    'modus': modus,
    'sender': sender,
    'titel': titel,
    'spielt': spielt,
    'ausgabe': ausgabe,
    'lautstaerke': 80,
    'zufall': false,
    'favoriten': favoriten,
    'position_ms': 60000,
    'sender_name': sender == 'favoriten' ? 'Lieblingstitel' : 'Nachtschicht FM',
    'url': 'https://m.example/x/$titel.mp3',
    'laeuft': {
      'id': titel,
      'titel': titel == 'a1' ? 'Erste' : 'Zweite',
      'kuenstler': 'Kuenstlerin',
      'dauer_ms': 180000,
      'lizenz': 'CC0',
    },
  },
};

void main() {
  test('state takes the music and counts the position on', () {
    final z = Zustand()..anwenden(stand());
    final spaeter = z.musikEmpfangen!.add(const Duration(seconds: 5));
    expect(z.musikPosition(spaeter), 65000);
    z.anwenden(stand(spielt: false));
    expect(z.musikPosition(spaeter), 60000);
    z.anwenden(katalog());
    expect(z.musikSender.length, 2);
    expect(z.musikTitel['b1']!['titel'], 'Jazz');
  });

  test('silent playback follows where the music plays', () {
    final w = StummeWiedergabe()..hier = true;
    final z = Zustand()..anwenden(stand(ausgabe: 'handy'));
    w.abgleichen(z);
    expect(w.url, 'https://m.example/x/a1.mp3');
    z.anwenden(stand(ausgabe: 'pc'));
    w.abgleichen(z);
    expect([w.hier, w.url], [false, '']);
  });

  testWidgets('music app: tune in, library, favourite, play on the phone', (
    t,
  ) async {
    final (ersatz, nivos) = await starten(t);
    ersatz.nachricht({
      'typ': 'handy_geaendert',
      'handy': handy({
        'installiert': ['einstellungen', 'status', 'store', 'musik'],
      }),
    });
    ersatz.nachricht(stand());
    await ruhig(t);
    await oeffnen(t, 'musik');
    expect(ersatz.typen(), contains('musik_katalog_holen'));
    ersatz.nachricht(katalog());
    await ruhig(t);
    expect(find.text('Erste'), findsOneWidget);
    // Radio: no skipping.
    final weiter = t.widget<IconButton>(find.byKey(const Key('musik_weiter')));
    expect(weiter.onPressed, isNull);
    await t.tap(find.byKey(const Key('musik_sender_blaue_stunde')));
    expect(ersatz.gesendet.last['aenderung'], {
      'aktion': 'sender',
      'sender': 'blaue_stunde',
      'modus': 'radio',
    });
    // Library: open a station and play a track.
    await t.tap(find.text('Mediathek'));
    await ruhig(t);
    await t.tap(find.byKey(const Key('musik_sender_nachtschicht')));
    await ruhig(t);
    await t.tap(find.byKey(const Key('musik_titel_a2')));
    expect(ersatz.gesendet.last['aenderung'], {
      'aktion': 'titel',
      'titel': 'a2',
      'sender': 'nachtschicht',
    });
    await t.tap(find.byKey(const Key('musik_favorit')));
    expect(ersatz.gesendet.last['aenderung'], {
      'aktion': 'favorit',
      'titel': 'a1',
      'an': true,
    });
    // This phone takes over.
    await t.tap(find.byKey(const Key('musik_hier')));
    expect(ersatz.gesendet.last['aenderung'], {
      'aktion': 'ausgabe',
      'ausgabe': 'handy',
    });
    expect(nivos.musik.hier, isTrue);
    ersatz.nachricht(stand(ausgabe: 'handy'));
    await ruhig(t);
    expect((nivos.musik as StummeWiedergabe).url, contains('a1.mp3'));
    await beenden(t, nivos);
  });
}
