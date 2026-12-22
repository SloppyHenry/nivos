import 'dart:async';

import 'package:nivos/kern/anmeldung.dart';
import 'package:nivos/kern/leitung.dart';

/// A server that exists only in the test.
class Ersatz implements Leitung {
  StreamController<Map<String, dynamic>> ereignisse = StreamController();
  final gesendet = <Map<String, dynamic>>[];
  Zugang? zugang;
  AnmeldeFehler? ablehnen;
  int verbunden = 0;
  int erneuert = 0;
  final vergessene = <String>[];
  String geraetToken = 'geraet';

  @override
  Future<Sitzung> anmelden(Zugang z) async {
    zugang = z;
    if (istKopplung(z.code)) {
      return Sitzung(
        code: z.code,
        name: '',
        token: '',
        serverName: lokalesSpiel,
      );
    }
    return Sitzung(
      code: 'NIVO-2345-6789',
      name: 'anna',
      token: 'eins',
      geraetToken: geraetToken,
      serverName: 'Neonhafen',
    );
  }

  @override
  Future<String> erneuern(Sitzung s) async {
    if (ablehnen != null) throw ablehnen!;
    return 'neu${++erneuert}';
  }

  @override
  Future<void> vergessen(Sitzung s) async => vergessene.add(s.geraetToken);

  @override
  Future<Stream<Map<String, dynamic>>> verbinden(Sitzung s) async {
    verbunden++;
    ereignisse = StreamController();
    return ereignisse.stream;
  }

  /// Place the coordinator reports; tests change it.
  Map<String, dynamic> ort = {'ziel': ''};
  int gekoppelt = 0;

  @override
  Future<({String geraetToken, String nick})> kontoKoppeln(String link) async {
    if (ablehnen != null) throw ablehnen!;
    gekoppelt++;
    return (geraetToken: geraetToken, nick: 'anna');
  }

  @override
  Future<Map<String, dynamic>> ortHolen(String g) async => ort;

  @override
  Future<Sitzung> sitzungFuerOrt(
    String g,
    String nick,
    Map<String, dynamic> o,
  ) async => Sitzung(
    code: codeFuerOrt(o),
    name: nick,
    token: 'ort',
    geraetToken: g,
    serverName: '${o['name'] ?? ''}',
    ziel: '${o['ziel']}',
  );

  @override
  Future<void> senden(Map<String, dynamic> n) async => gesendet.add(n);

  @override
  Future<void> trennen() async {}

  void offen() => ereignisse.add({'art': 'offen', 'konto': 'k1'});

  void nachricht(Map<String, dynamic> n) =>
      ereignisse.add({'art': 'nachricht', 'nachricht': n});

  List<Object?> typen() => [for (final m in gesendet) m['typ']];
}

Map<String, dynamic> leben({Map<String, dynamic>? schicht}) => {
  'ruf': {'ansehen': 21.0, 'strassenruf': 4.0},
  'schicht': ?schicht,
  'immobilien': [
    {'id': 'wg', 'typ': 'WG-Zimmer', 'x': 900.0, 'z': 1200.0},
  ],
  'fahrzeuge': [],
  'inventar': [
    {'id': 'pommes', 'anzahl': 3.0, 'name': 'Pommes-Tüte'},
  ],
  'kontakte': [
    {
      'id': 'npc:tierarzt',
      'art': 'npc',
      'name': 'Dr. Wolke',
      'rolle': 'tierarzt',
    },
    {'id': 'k2', 'art': 'spieler', 'name': 'Ben', 'online': true},
    {
      'id': 'bew:7',
      'art': 'bewohner',
      'name': 'Eva Lang',
      'rolle': 'Bewohner · freundlich',
      'beziehung': 35,
    },
  ],
  'handys': [
    {'id': 'start', 'modell': 'tasten', 'farbe': '#3a3f4b'},
  ],
  'huellen': [
    {'id': 'h1', 'farbe': '#ff2fd0', 'muster': 'karo'},
  ],
  'aktives_handy': 'start',
  'apps_gekauft': [],
};

Map<String, dynamic> handy([Map<String, dynamic> aenderung = const {}]) => {
  'hintergrund': 'standard',
  'modus': 'dunkel',
  'akzent': '#a05cff',
  'schrift': 'normal',
  'anordnung': [],
  'sprache': 'de',
  'zeitformat': '24h',
  'einheiten': 'metrisch',
  'benachrichtigungen': {},
  'ruhezeiten': {'an': false, 'von': 1320, 'bis': 420},
  'datenschutz': {'online_sichtbar': true, 'ruf_sichtbar': false},
  'installiert': [
    'einstellungen',
    'status',
    'kontakte',
    'nachrichten',
    'store',
    'kamera',
    'jobs',
    'auftraege',
    'rechner',
  ],
  'profilbild': 'froh',
  ...aenderung,
};

/// What the server sends right after connecting.
List<Map<String, dynamic>> begruessung() => [
  {
    'typ': 'zustand',
    'zustand': {
      'profil': {'name': 'Anna'},
      'geld': {'bar': 200.0, 'konto': 50.0},
      'uhr': {'sekunden': 90.0},
      'leben': leben(),
      'handy': handy(),
    },
  },
  {
    'typ': 'angebot',
    'apps': [
      {'id': 'einstellungen', 'name': 'Einstellungen', 'system': true},
      {'id': 'jobs', 'name': 'Jobs'},
      {'id': 'rechner', 'name': 'Rechner'},
      {'id': 'wuerfel', 'name': 'Würfel', 'preis': 20},
      {'id': 'neonlicht', 'name': 'Neonlicht', 'preis': 35, 'min_ansehen': 10},
    ],
    'jobs': [
      {'id': 'pommesbude', 'name': 'Pommesbude', 'lohn': 48, 'dauer': 480},
    ],
  },
  {
    'typ': 'post_stand',
    'post': {
      'nachrichten': [
        {'id': 1.0, 'mit': 'k2', 'von': 'k2', 'text': 'Bist du am Hafen?'},
      ],
      'gelesen': {},
      'namen': {'k2': 'Ben'},
    },
  },
];
