// Renders the main screens to PNG files: flutter test test/bilder_test.dart
// --dart-define=BILDER=<dir> --dart-define=FONTS=<flutter material_fonts dir>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/app.dart';
import 'package:nivos/apps/gesicht.dart';
import 'package:nivos/kern/nivos.dart';
import 'package:nivos/kern/tresor.dart';

import 'hilfe/ersatz.dart';
import 'musik_test.dart' show katalogBild, standBild;
import 'mobil_test.dart'
    show eauto, gebaeudeBild, mitAuto, routeBild, stadtplanBild;

const ziel = String.fromEnvironment('BILDER');
const fonts = String.fromEnvironment('FONTS');

Future<void> schrift(String familie, List<String> dateien) async {
  final lader = FontLoader(familie);
  for (final d in dateien) {
    final bytes = File('$fonts/$d').readAsBytesSync();
    lader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await lader.load();
}

/// The app's own fonts from assets/fonts.
Future<void> eigene(String familie, List<String> dateien) async {
  final lader = FontLoader(familie);
  for (final d in dateien) {
    final bytes = File('assets/fonts/$d').readAsBytesSync();
    lader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await lader.load();
}

void main() {
  testWidgets('screens', skip: ziel.isEmpty, (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await schrift('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf']);
      await schrift('MaterialIcons', ['MaterialIcons-Regular.otf']);
      await eigene('Pixel', ['Silkscreen-Regular.ttf', 'Silkscreen-Bold.ttf']);
      await eigene('Plex', [
        'IBMPlexSans-Regular.ttf',
        'IBMPlexSans-Medium.ttf',
      ]);
      await eigene('PlexMono', ['IBMPlexMono-Regular.ttf']);
      await GesichtsAtlas.laden();
    });
    final rahmen = GlobalKey();
    final ersatz = Ersatz();
    final nivos = Nivos(
      ersatz,
      MerkTresor(),
      uhr: () => DateTime(2026, 12, 7, 20, 15),
    );

    Future<void> ruhig() async {
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> bild(String name) async {
      await ruhig();
      await t.runAsync(() async {
        final r =
            rahmen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final png = await (await r.toImage(pixelRatio: 1))
            .toByteData(format: ui.ImageByteFormat.png);
        File('$ziel/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    Future<void> tippen(String key) async {
      await t.tap(find.byKey(Key(key)));
      await ruhig();
    }

    await t.pumpWidget(
      RepaintBoundary(
        key: rahmen,
        child: NivosApp(nivos: nivos, mimik: KeineMimik()),
      ),
    );
    await ruhig();
    await t.tap(find.byKey(const Key('ohne_code')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('code')), 'NIVO-2345-6789');
    await tippen('verbinden');
    ersatz.offen();
    begruessung().forEach(ersatz.nachricht);
    ersatz.nachricht({
      'typ': 'geld_geaendert',
      'betrag': 48,
      'bar': 248,
      'konto': 50,
    });
    await ruhig();
    await t.pump(const Duration(seconds: 5));
    await bild('1_sperre');
    await tippen('sperre');
    await bild('2_start');
    await tippen('statusleiste');
    await bild('3_zentrale');
    await tippen('statusleiste');
    for (final (nr, app) in [
      (4, 'einstellungen'),
      (5, 'store'),
      (6, 'status'),
    ]) {
      await tippen('app_$app');
      await bild('${nr}_$app');
      await tippen('zurueck');
    }
    await tippen('app_jobs');
    await bild('10_jobs');
    await tippen('zurueck');
    await tippen('app_auftraege');
    ersatz.nachricht({
      'typ': 'markt_stand',
      'auftraege': [
        for (final (id, von, titel, art, lohn, status) in [
          ('a3', 'k7', 'Dach für mein Haus am Hafen', 'bauen', 450, 'offen'),
          ('a2', 'k8', '20 Holzbretter besorgen', 'besorgen', 120, 'offen'),
          ('a1', 'k9', 'Paket zum Neonhafen bringen', 'liefern', 60, 'offen'),
        ])
          {
            'id': id,
            'von': von,
            'von_name': {'k7': 'Mara', 'k8': 'Jonas', 'k9': 'Lio'}[von],
            'titel': titel,
            'text': id == 'a3' ? 'Flachdach, schwarz, mit Neonkante' : '',
            'art': art,
            'lohn': lohn,
            'status': status,
            'erstellt': 0,
            'bis': DateTime(2026, 12, 9, 18).millisecondsSinceEpoch ~/ 1000,
          },
      ],
    });
    await bild('11_auftraege');
    await tippen('zurueck');
    await tippen('app_einstellungen');
    await tippen('seite_darstellung');
    await bild('4b_darstellung');
    await tippen('einstellungen_zurueck');
    await tippen('seite_apps');
    await tippen('app_seite_rechner');
    await bild('4c_app_rechner');
    await tippen('zurueck');
    final g = await t.startGesture(
      t.getCenter(find.byKey(const Key('app_jobs'))),
    );
    await t.pump(const Duration(milliseconds: 700));
    await g.up();
    await t.pump(const Duration(milliseconds: 130));
    await bild('9_bearbeiten');
    await tippen('fertig');
    await tippen('app_nachrichten');
    await tippen('chat_k2');
    await bild('7_nachrichten');
    await tippen('zurueck');
    await tippen('app_kamera');
    await tippen('zelle_verliebt');
    await bild('8_kamera');
    await tippen('zurueck');
    await mitAuto(ersatz, eauto(wh: 13200, x: 104, z: 20));
    ersatz.nachricht(stadtplanBild());
    ersatz.nachricht({
      'typ': 'ort',
      'anfrage_id': 9,
      'ort': {'x': 30.0, 'z': -120.0, 'yaw': 0.0, 'modus': 1},
    });
    await ruhig();
    await tippen('app_eauto');
    await bild('12_eauto');
    await tippen('zurueck');
    await tippen('app_laden');
    await bild('13_laden');
    await tippen('zurueck');
    await tippen('app_navi');
    ersatz.nachricht(routeBild());
    await ruhig();
    ersatz.nachricht(gebaeudeBild());
    await ruhig();
    await bild('14_navi');
    await tippen('zurueck');
    ersatz.nachricht({
      'typ': 'handy_geaendert',
      'handy': handy({
        'installiert': ['einstellungen', 'status', 'store', 'musik'],
      }),
    });
    ersatz.nachricht(standBild());
    await ruhig();
    await tippen('app_musik');
    ersatz.nachricht(katalogBild());
    await ruhig();
    final ort = t.element(find.byKey(const Key('musik_jetzt')));
    await t.runAsync(() async {
      for (final id in [
        'nachtschicht',
        'neon84',
        'blaue_stunde',
        'klavierbar',
        'orbit',
        'kino',
        'pixelpark',
        'untergrund',
      ]) {
        await precacheImage(AssetImage('assets/sender/sender_$id.png'), ort);
      }
    });
    await ruhig();
    await bild('15_musik_radio');
    await t.tap(find.text('Mediathek'));
    await ruhig();
    await tippen('musik_sender_blaue_stunde');
    ersatz.nachricht(standBild(liste: true));
    await ruhig();
    await bild('16_musik_mediathek');
    await t.pumpWidget(const SizedBox());
    nivos.dispose();
  });
}
