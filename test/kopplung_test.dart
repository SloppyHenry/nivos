import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nivos/app.dart';
import 'package:nivos/apps/gesicht.dart';
import 'package:nivos/kern/leitung.dart';
import 'package:nivos/kern/nivos.dart';
import 'package:nivos/kern/tresor.dart';

import 'app_test.dart' show beenden, ruhig;
import 'hilfe/ersatz.dart';

const link =
    'nivo://handy/abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz?k=abcdefghijklmnopqrstuvwxyz';

void main() {
  test('pairing links and saved sessions', () {
    expect(istKopplung(' NIVO://HANDY/x?k=1'), true);
    expect(istKopplung('NIVO-2345-6789'), false);
    final s = Sitzung.aus({'code': link, 'token': ''});
    expect(s?.lokal, true, reason: 'a pairing needs no token');
    expect(Sitzung.aus({'code': 'NIVO-X', 'token': ''}), isNull);
  });

  testWidgets('a pasted pairing link signs in without an account and is kept', (
    t,
  ) async {
    t.view.physicalSize = const Size(420, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final tresor = MerkTresor();
    final ersatz = Ersatz();
    final nivos = Nivos(ersatz, tresor);
    await t.pumpWidget(NivosApp(nivos: nivos, mimik: KeineMimik()));
    await ruhig(t);
    expect(find.byKey(const Key('scannen')), findsOneWidget);
    await t.tap(find.byKey(const Key('ohne_code')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('code')), link);
    await t.tap(find.byKey(const Key('verbinden')));
    await ruhig(t);
    ersatz.offen();
    await ruhig(t);
    expect(nivos.eingerichtet, true);
    expect(nivos.sitzung?.serverName, lokalesSpiel);
    expect(tresor.faecher['sitzung']!['code'], link);
    // A new code in the game: the old pairing is refused and the app forgets it.
    ersatz.ereignisse.add({
      'art': 'zu',
      'grund': 'Kopplung ungültig: Code im Spiel neu scannen',
    });
    await ruhig(t);
    expect(tresor.faecher.containsKey('sitzung'), false);
    expect(find.byKey(const Key('scannen')), findsOneWidget);
    expect(ersatz.vergessene, isEmpty);
    await beenden(t, nivos);
  });

  testWidgets('pairing replaces a server login', (t) async {
    final ersatz = Ersatz();
    final nivos = Nivos(ersatz, MerkTresor());
    await t.pumpWidget(NivosApp(nivos: nivos, mimik: KeineMimik()));
    await ruhig(t);
    await nivos.anmelden(
      const Zugang(code: 'NIVO-2345-6789', name: 'a', passwort: 'b'),
    );
    ersatz.offen();
    await ruhig(t);
    await nivos.koppeln(link);
    await ruhig(t);
    expect(nivos.sitzung?.lokal, true);
    expect(ersatz.vergessene, ['geraet']);
    await beenden(t, nivos);
  });

  test('the account pairing follows the player from game to game', () async {
    final tresor = MerkTresor();
    final ersatz = Ersatz();
    final nivos = Nivos(ersatz, tresor);
    final handyZiel = 'nivo://handy/${'a' * 52}';
    ersatz.ort = {
      'ziel': handyZiel,
      'adressen': ['192.168.1.5:4000'],
      'name': 'Lokales Spiel',
    };
    await nivos.koppeln('nivo://konto/ABCD-EFGH');
    await Future<void>.delayed(Duration.zero);
    expect(nivos.gekoppelt, true);
    expect(tresor.faecher['konto']!['nick'], 'anna');
    expect(nivos.sitzung?.ziel, handyZiel);
    expect(nivos.sitzung?.code, '$handyZiel?a=192.168.1.5:4000');
    expect(ersatz.verbunden, 1);
    await nivos.abmelden();
    expect(tresor.faecher.containsKey('konto'), false);
    expect(ersatz.vergessene, [
      'geraet',
    ], reason: 'device login ends at the coordinator');
    nivos.dispose();
  });

  test('places the app cannot reach give a hint instead of a connection', () {
    expect(codeFuerOrt({'ziel': 'wss://server.example'}), '');
    expect(codeFuerOrt({'ziel': 'nivo://join/abc'}), 'nivo://join/abc');
    expect(istKontoKopplung(' NIVO://KONTO/ABCD'), true);
  });
}
