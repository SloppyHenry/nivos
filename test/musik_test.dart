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
        'name': 'Night Shift FM',
        'genre': 'Lofi',
        'beschreibung': '',
        'farbe': '#ffb347',
        'titel': ['a1', 'a2'],
      },
      {
        'id': 'blaue_stunde',
        'name': 'Blue Hour',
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
  bool? hoerbar,
  List<String> favoriten = const [],
}) => {
  'typ': 'musik_stand',
  'musik': {
    'modus': modus,
    'sender': sender,
    'titel': titel,
    'spielt': spielt,
    'ausgabe': ausgabe,
    'hoerbar': ?hoerbar,
    'lautstaerke': 80,
    'zufall': false,
    'favoriten': favoriten,
    'position_ms': 60000,
    'sender_name': sender == 'favoriten' ? 'Lieblingstitel' : 'Night Shift FM',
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

const _sender = [
  ('nachtschicht', 'Night Shift FM', 'Lo-fi & Chillhop', '#ffb347'),
  ('neon84', 'Neon 84', 'Synthwave & Retrowave', '#ff5fa2'),
  ('blaue_stunde', 'Blue Hour', 'Jazz & Lounge', '#5b8cff'),
  ('klavierbar', 'Piano Bar', 'Piano', '#e8d7b0'),
  ('orbit', 'Orbit', 'Ambient & Space', '#7ad7f0'),
  ('kino', 'Midnight Cinema', 'Cinematic & Neoclassical', '#c9a26b'),
  ('pixelpark', 'Pixel Park', 'Chiptune & Game Beats', '#8cff7a'),
  ('untergrund', 'Underground', 'Downtempo, Dub & Electronic', '#b48cff'),
];
const _jazz = [
  'Bossa Antigua',
  'Night in Venice',
  'Smooth Lovin',
  'Study And Relax',
  'Cool Vibes',
  'Airport Lounge',
  'Lobby Time',
  'Groove Grove',
];

/// Catalog and state for the screenshots (bilder_test.dart).
Map<String, dynamic> katalogBild() => {
  'typ': 'musik_katalog',
  'katalog': {
    'basis_url': 'https://m.example/',
    'sender': [
      for (final (id, name, genre, farbe) in _sender)
        {
          'id': id,
          'name': name,
          'genre': genre,
          'farbe': farbe,
          'titel': id == 'blaue_stunde'
              ? [for (var i = 0; i < _jazz.length; i++) 'j$i']
              : ['n$id'],
        },
    ],
    'titel': [
      for (var i = 0; i < _jazz.length; i++)
        {
          'id': 'j$i',
          'titel': _jazz[i],
          'kuenstler': 'Kevin MacLeod (incompetech.com)',
          'dauer_ms': 200000 + i * 17000,
          'lizenz': 'CC-BY-4.0',
        },
      for (final (id, _, _, _) in _sender)
        {
          'id': 'n$id',
          'titel': 'City In The Rearview',
          'kuenstler': 'HoliznaCC0',
          'dauer_ms': 150000,
          'lizenz': 'CC0',
        },
    ],
  },
};

Map<String, dynamic> standBild({bool liste = false}) => {
  'typ': 'musik_stand',
  'musik': {
    'modus': liste ? 'liste' : 'radio',
    'sender': liste ? 'blaue_stunde' : 'nachtschicht',
    'titel': liste ? 'j1' : 'nnachtschicht',
    'spielt': true,
    'ausgabe': liste ? 'handy' : 'pc',
    'lautstaerke': 80,
    'favoriten': ['j1'],
    'position_ms': liste ? 74000 : 52000,
    'sender_name': liste ? 'Blue Hour' : 'Night Shift FM',
    'url': 'https://m.example/x.mp3',
    'laeuft': liste
        ? {
            'id': 'j1',
            'titel': 'Night in Venice',
            'kuenstler': 'Kevin MacLeod (incompetech.com)',
            'dauer_ms': 217000,
            'lizenz': 'CC-BY-4.0',
          }
        : {
            'id': 'nnachtschicht',
            'titel': 'City In The Rearview',
            'kuenstler': 'HoliznaCC0',
            'dauer_ms': 150000,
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

  test('music counts as heard only where it sounds', () {
    bool klingt(Map<String, dynamic> n) => (Zustand()..anwenden(n)).musikKlingt;
    expect(klingt(stand()), isTrue, reason: 'older server without hoerbar');
    expect(klingt(stand(hoerbar: true)), isTrue);
    expect(klingt(stand(hoerbar: false)), isFalse);
    expect(klingt(stand(ausgabe: 'handy', hoerbar: false)), isTrue);
    expect(klingt(stand(spielt: false)), isFalse);
  });

  testWidgets('on foot without headphones the first tap plays', (t) async {
    final (ersatz, nivos) = await starten(t);
    ersatz.nachricht({
      'typ': 'handy_geaendert',
      'handy': handy({
        'installiert': ['einstellungen', 'status', 'store', 'musik'],
      }),
    });
    ersatz.nachricht(stand(hoerbar: false));
    await ruhig(t);
    await oeffnen(t, 'musik');
    ersatz.nachricht(katalog());
    await ruhig(t);
    final knopf = find.byKey(const Key('musik_spielen'));
    await t.tap(knopf);
    expect(ersatz.gesendet.last['aenderung'], {'aktion': 'spielen'});
    ersatz.nachricht(stand(hoerbar: true));
    await ruhig(t);
    await t.tap(knopf);
    expect(ersatz.gesendet.last['aenderung'], {'aktion': 'pause'});
    await beenden(t, nivos);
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
