import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/apps/karte3d.dart';
import 'package:nivos/kern/zustand.dart';

import 'app_test.dart' show beenden, oeffnen, ruhig, starten;
import 'hilfe/ersatz.dart';

/// The electric car as the server sends it.
Map<String, dynamic> eauto({
  double wh = 20000,
  bool abgestellt = true,
  double x = 104,
  double z = 6,
  String modell = 'platzhalter',
}) => {
  'id': 'eauto',
  'typ': 'eauto',
  'modell': modell,
  'x': x,
  'z': z,
  'yaw': 1.57,
  'akku': wh * 100 ~/ 40000,
  'akku_max': 40000.0,
  'wh': wh,
  'abgestellt': abgestellt,
  'reichweite_m': wh / 2,
};

Map<String, dynamic> stadtplan() => {
  'typ': 'stadtplan',
  'anfrage_id': 1,
  'plan': {
    'strassen': [
      {
        'k': 3,
        'p': [
          [0, 0],
          [400, 0],
          [400, 400],
        ],
      },
    ],
    'grenzen': [0, 0, 400, 400],
    'saeulen': [
      {'id': 's1', 'name': 'Ladepunkt Volt', 'x': 100.0, 'z': 6.5, 'yaw': 0},
      {'id': 's2', 'name': 'Ladepunkt Ampere', 'x': 393.5, 'z': 300, 'yaw': 0},
    ],
    'tarif': {
      'preis_zehntel_kwh': 6,
      'leistung_wh_s': 33,
      'verbrauch_wh_m': 2.0,
      'akku_wh': 40000,
      'lade_abstand_m': 15.0,
    },
  },
};

/// A small grid city for the screenshots: 7 × 7 blocks of 100 m, a boulevard and a highway.
Map<String, dynamic> stadtplanBild() {
  final strassen = <Map<String, dynamic>>[
    for (var i = -3; i <= 3; i++) ...[
      {
        'k': i == 0 ? 1 : 3,
        'p': [
          [i * 100, -300],
          [i * 100, 300],
        ],
      },
      {
        'k': i == 0 ? 0 : 3,
        'p': [
          [-300, i * 100],
          [300, i * 100],
        ],
      },
    ],
    {
      'k': 9,
      'p': [
        [-360, 340],
        [-100, 360],
        [200, 330],
        [380, 360],
      ],
    },
  ];
  final plan = stadtplan();
  final inhalt = Zustand.karte(plan['plan']);
  return {
    ...plan,
    'plan': {
      ...inhalt,
      'strassen': strassen,
      'grenzen': [-360, -300, 380, 360],
      'gebaeude_teile': 1,
      'gebaeude': [
        for (var x = -3; x < 3; x++)
          for (var z = -3; z < 3; z++) ...[
            for (final (dx, dz) in [(12, 12), (55, 12), (12, 55), (55, 55)])
              {
                'h':
                    8 +
                    ((x * 7 + z * 13 + dx + dz) % 9) *
                        (x.abs() + z.abs() < 2 ? 14 : 4),
                'p': [
                  [x * 100 + dx, z * 100 + dz],
                  [x * 100 + dx + 33, z * 100 + dz],
                  [x * 100 + dx + 33, z * 100 + dz + 33],
                  [x * 100 + dx, z * 100 + dz + 33],
                ],
              },
          ],
      ],
      'saeulen': [
        {'id': 's1', 'name': 'Ladepunkt Volt', 'x': 106.5, 'z': 20, 'yaw': 0},
        {
          'id': 's2',
          'name': 'Ladepunkt Ampere',
          'x': -206.5,
          'z': 250,
          'yaw': 0,
        },
        {
          'id': 's3',
          'name': 'Ladepunkt Funke',
          'x': 250,
          'z': -206.5,
          'yaw': 0,
        },
        {
          'id': 's4',
          'name': 'Ladepunkt Blitz',
          'x': -250,
          'z': -106.5,
          'yaw': 0,
        },
      ],
    },
  };
}

/// The buildings of [stadtplanBild] as the one part the server sends.
Map<String, dynamic> gebaeudeBild() => {
  'typ': 'gebaeude',
  'anfrage_id': 3,
  'teil': {
    'teil': 0,
    'teile': 1,
    'gebaeude': Zustand.karte(stadtplanBild()['plan'])['gebaeude'],
  },
};

Map<String, dynamic> routeBild() => {
  'typ': 'navi_route',
  'navi': {
    'ziel': {'x': -206.5, 'z': 250, 'name': 'Ladepunkt Ampere'},
    'punkte': [
      [30, -120],
      [0, -120],
      [0, 200],
      [-200, 200],
      [-200, 250],
      [-206.5, 250],
    ],
    'meter': 606,
  },
};

Future<void> mitAuto(Ersatz ersatz, Map<String, dynamic> auto) async {
  ersatz.nachricht({
    'typ': 'handy_geaendert',
    'handy': handy({
      'installiert': [
        'einstellungen',
        'status',
        'kontakte',
        'nachrichten',
        'store',
        'kamera',
        'eauto',
        'laden',
        'navi',
        'taxi',
      ],
    }),
  });
  ersatz.nachricht({
    'typ': 'leben_geaendert',
    'leben': {
      ...leben(),
      'fahrzeuge': [auto],
    },
  });
}

void main() {
  test('3D camera finds the ground under the screen middle', () {
    final k = Kamera(zielX: 50, zielZ: -20, abstand: 300, drehung: 0.7);
    final b = k.blick(const Size(400, 600));
    final p = b.boden(const Offset(200, 300))!;
    expect((p.x - 50).abs() < 1e-6 && (p.z + 20).abs() < 1e-6, true);
    final o = b.punkt((x: 50, y: 0, z: -20))!;
    expect((o - const Offset(200, 300)).distance < 1e-6, true);
    k.schieben(0, 100, 600);
    expect(k.zielX != 50 || k.zielZ != -20, true);
    k.zoomen(1000);
    expect(k.abstand, Kamera.minAbstand);
  });

  test('state keeps map, place and route', () {
    final z = Zustand();
    z.anwenden(stadtplan());
    z.anwenden({
      'typ': 'leben_geaendert',
      'leben': {
        'fahrzeuge': [eauto()],
        'ladung': {
          'saeule': 's1',
          'start': 1000.0,
          'wh_start': 20000.0,
          'wh_ziel': 40000.0,
          'bezahlt': 12.0,
        },
      },
    });
    expect(z.saeulen.length, 2);
    expect(z.whJetzt(DateTime.fromMillisecondsSinceEpoch(1100 * 1000)), 23300);
    expect(z.whJetzt(DateTime.fromMillisecondsSinceEpoch(9000 * 1000)), 40000);
    expect(z.preis(20000), 12);
    z.anwenden({
      'typ': 'navi_route',
      'navi': {
        'ziel': {'x': 400, 'z': 380, 'name': 'Ecke'},
        'punkte': [
          [10, 0],
          [400, 0],
          [400, 380],
        ],
        'meter': 770,
      },
    });
    expect(z.navi['meter'], 770);
    z.anwenden({
      'typ': 'navi_route',
      'navi': {
        'ziel': {'name': 'Ecke'},
        'angekommen': 1,
      },
    });
    expect([z.navi.isEmpty, z.angekommen['name']], [true, 'Ecke']);
    // Opened later: the running route comes with the state.
    z.anwenden({
      'typ': 'zustand',
      'zustand': {
        'navi': {
          'ziel': {'x': 400, 'z': 380},
          'punkte': [
            [10, 0],
            [400, 0],
          ],
          'meter': 390,
        },
      },
    });
    expect(z.navi['meter'], 390);
    z.anwenden({
      'typ': 'zustand',
      'zustand': {'navi': {}},
    });
    expect(z.navi.isEmpty, true);
  });

  testWidgets('e-car shows the battery and guides to the car', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitAuto(ersatz, eauto());
    await ruhig(t);
    await oeffnen(t, 'eauto');
    expect(ersatz.typen(), containsAll(['stadtplan_holen', 'ort_holen']));
    ersatz.nachricht(stadtplan());
    await ruhig(t);
    expect(find.text('50 %'), findsOneWidget);
    expect(find.text('Reichweite 10.0 km'), findsOneWidget);
    await t.tap(find.byKey(const Key('eauto_hin')));
    final m = ersatz.gesendet.last;
    expect([m['typ'], m['x'], m['name']], ['navi_ziel', 104.0, 'Mein Auto']);
    await beenden(t, nivos);
  });

  testWidgets('charging starts only where the car stands', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitAuto(ersatz, eauto());
    await ruhig(t);
    await oeffnen(t, 'laden');
    ersatz.nachricht(stadtplan());
    await ruhig(t);
    expect(find.text('0,60 Gelt / kWh'), findsOneWidget);
    expect(find.byKey(const Key('laden_s2')), findsNothing);
    await t.tap(find.byKey(const Key('laden_s1')));
    expect(ersatz.gesendet.last['typ'], 'laden_starten');
    expect(ersatz.gesendet.last['saeule'], 's1');
    await t.tap(find.byKey(const Key('hin_s2')));
    expect(ersatz.gesendet.last['name'], 'Ladepunkt Ampere');
    ersatz.nachricht({
      'typ': 'leben_geaendert',
      'leben': {
        ...leben(),
        'fahrzeuge': [eauto()],
        'ladung': {
          'saeule': 's1',
          'start': DateTime.now().millisecondsSinceEpoch ~/ 1000,
          'wh_start': 20000.0,
          'wh_ziel': 40000.0,
          'bezahlt': 12.0,
        },
      },
    });
    await ruhig(t);
    expect(find.byKey(const Key('laden_laeuft')), findsOneWidget);
    await t.tap(find.byKey(const Key('laden_stopp')));
    expect(ersatz.gesendet.last['typ'], 'laden_beenden');
    await beenden(t, nivos);
  });

  testWidgets('navigation sets goals from the map and shortcuts', (t) async {
    final (ersatz, nivos) = await starten(t);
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
    await t.tap(find.byKey(const Key('navi_karte')));
    final tap = ersatz.gesendet.last;
    expect([tap['typ'], tap['name']], ['navi_ziel', 'Kartenpunkt']);
    // The map opens on the player: tapping its middle aims there.
    expect(
      ((tap['x'] as num) - 10).abs() < 1 && (tap['z'] as num).abs() < 1,
      true,
    );
    expect(
      ersatz.gesendet.where((m) => m['typ'] == 'gebaeude_holen').single['teil'],
      0,
    );
    ersatz.nachricht(gebaeudeBild());
    await ruhig(t);
    expect(ersatz.typen().where((m) => m == 'gebaeude_holen').length, 1);
    await t.tap(find.byKey(const Key('navi_saeule')));
    expect(ersatz.gesendet.last['name'], 'Ladepunkt Volt');
    ersatz.nachricht({
      'typ': 'navi_route',
      'navi': {
        'ziel': {'x': 400, 'z': 380, 'name': 'Ecke'},
        'punkte': [
          [10, 0],
          [400, 0],
          [400, 380],
        ],
        'meter': 770,
        'sekunden': 130,
        'schritte': [
          {'art': 'rechts', 'x': 400, 'z': 0, 'bei_m': 390},
          {'art': 'ziel', 'x': 400, 'z': 380, 'bei_m': 770},
        ],
      },
    });
    await ruhig(t);
    expect(find.text('Ecke · 0.8 km · 3 min'), findsOneWidget);
    expect(find.byKey(const Key('navi_schritt')), findsOneWidget);
    await t.tap(find.byKey(const Key('navi_schritt')));
    await ruhig(t);
    expect(find.byKey(const Key('navi_schritte')), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await ruhig(t);
    await t.tap(find.byKey(const Key('navi_loeschen')));
    expect(ersatz.gesendet.last['loeschen'], 1);
    await t.pump(const Duration(seconds: 4));
    expect(ersatz.gesendet.last['typ'], 'ort_holen');
    await beenden(t, nivos);
  });

  testWidgets('taxi: price to a goal, order, paid', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitAuto(ersatz, eauto());
    await ruhig(t);
    await oeffnen(t, 'taxi');
    await t.tap(find.byKey(const Key('taxi_ziel_heim_wg')));
    await ruhig(t);
    final frage = ersatz.gesendet.last;
    expect(
      [frage['typ'], frage['x'], frage['z']],
      ['taxi_angebot', 900.0, 1200.0],
    );
    ersatz.nachricht({
      'typ': 'taxi_preis',
      'anfrage_id': frage['anfrage_id'],
      'angebot': {
        'meter': 1500,
        'preis': 23,
        'ziel': {'x': 900.0, 'z': 1200.0},
      },
    });
    await ruhig(t);
    expect(find.text('Bestellen · 23 Gelt'), findsOneWidget);
    await t.tap(find.byKey(const Key('taxi_bestellen')));
    final bestellt = ersatz.gesendet.last;
    expect([bestellt['typ'], bestellt['name']], ['taxi_fahrt', 'WG-Zimmer']);
    ersatz.nachricht({
      'typ': 'taxi_los',
      'fahrt': {
        'meter': 1500,
        'preis': 23,
        'punkte': [
          [0, 0],
        ],
        'ziel': {'x': 900.0, 'z': 1200.0, 'name': 'WG-Zimmer'},
      },
    });
    await ruhig(t);
    expect(find.byKey(const Key('taxi_bezahlt')), findsOneWidget);
    expect(find.byKey(const Key('taxi_angebot')), findsNothing);
    await beenden(t, nivos);
  });

  testWidgets('own car: locate, navigate there, tow after asking', (t) async {
    final (ersatz, nivos) = await starten(t);
    await mitAuto(ersatz, eauto(modell: 'car_jdm_coupe'));
    ersatz.nachricht({
      'typ': 'ort',
      'anfrage_id': 2,
      'ort': {'x': 104.0, 'z': 306.0, 'yaw': 0.0, 'modus': 1},
    });
    await ruhig(t);
    await oeffnen(t, 'eauto');
    expect(find.byKey(const Key('mein_auto')), findsOneWidget);
    expect(find.text('JDM-Coupé'), findsOneWidget);
    expect(find.text('Abgestellt'), findsOneWidget);
    expect(find.text('0.3 km von dir'), findsOneWidget);

    await t.tap(find.byKey(const Key('eauto_orten')));
    expect(ersatz.gesendet.last['typ'], 'auto_orten');
    ersatz.nachricht({
      'typ': 'auto_ort',
      'spieler_id': 'k1',
      'anfrage_id': ersatz.gesendet.last['anfrage_id'],
      'ort': {
        'x': 104.0,
        'z': 6.0,
        'yaw': 1.57,
        'geparkt': 1,
        'modell': 'car_jdm_coupe',
      },
    });
    await ruhig(t);
    expect(find.text('Gefunden: blinkt und hupt'), findsOneWidget);
    await t.tap(find.byKey(const Key('eauto_gefunden_ziel')));
    var m = ersatz.gesendet.last;
    expect(
      [m['typ'], m['x'], m['z'], m['name']],
      ['navi_ziel', 104.0, 6.0, 'Mein Auto'],
    );

    // Towing asks first; cancelling sends nothing.
    final vorher = ersatz.gesendet.length;
    await t.tap(find.byKey(const Key('eauto_abschleppen')));
    await t.pumpAndSettle();
    expect(find.textContaining('25 Gelt Bargeld'), findsOneWidget);
    await t.tap(find.text('Abbrechen'));
    await t.pumpAndSettle();
    expect(ersatz.gesendet.length, vorher);
    await t.tap(find.byKey(const Key('eauto_abschleppen')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('abschleppen_ja')));
    await t.pumpAndSettle();
    m = ersatz.gesendet.last;
    expect(m['typ'], 'auto_holen');
    ersatz.nachricht({
      'typ': 'fehler',
      'code': 'auto',
      'text': 'Dein Auto steht schon vor deiner Wohnung',
      'anfrage_id': m['anfrage_id'],
    });
    await ruhig(t);
    expect(
      find.text('Dein Auto steht schon vor deiner Wohnung'),
      findsOneWidget,
    );
    // Towed: the car stands somewhere else now.
    ersatz.nachricht({
      'typ': 'leben_geaendert',
      'leben': {
        ...leben(),
        'fahrzeuge': [eauto(modell: 'car_jdm_coupe', x: 104, z: 300)],
      },
    });
    await ruhig(t);
    expect(find.text('0.0 km von dir'), findsOneWidget);
    await beenden(t, nivos);
  });

  testWidgets('a car being driven shows on the road, no goal button', (
    t,
  ) async {
    final (ersatz, nivos) = await starten(t);
    await mitAuto(ersatz, eauto(abgestellt: false));
    await ruhig(t);
    await oeffnen(t, 'eauto');
    expect(find.text('Unterwegs'), findsOneWidget);
    expect(find.byKey(const Key('eauto_hin')), findsNothing);
    await beenden(t, nivos);
  });
}
