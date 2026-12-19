import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_test.dart' show beenden, oeffnen, ruhig, starten;

Map<String, dynamic> auftrag(
  String id,
  String von,
  String status, [
  String? nehmer,
]) => {
  'id': id,
  'von': von,
  'von_name': von == 'k1' ? 'Anna' : 'Ben',
  'titel': 'Dach bauen $id',
  'text': 'rote Ziegel',
  'art': 'bauen',
  'lohn': 80.0,
  'status': status,
  'nehmer': ?nehmer,
  'erstellt': 0.0,
  'bis': 4000000000.0,
};

void main() {
  testWidgets('order market: fetch, take, confirm and post', (t) async {
    final (ersatz, nivos) = await starten(t);
    final ich = nivos.zustand.ich;
    await oeffnen(t, 'auftraege');
    await ruhig(t);
    expect(ersatz.gesendet.last['typ'], 'markt_holen');
    ersatz.nachricht({
      'typ': 'markt_stand',
      'auftraege': [
        auftrag('a1', 'k9', 'offen'),
        auftrag('a2', ich, 'gemeldet', 'k9'),
      ],
    });
    await ruhig(t);
    await t.tap(find.byKey(const Key('annehmen_a1')));
    expect(ersatz.gesendet.last['aktion'], 'annehmen');
    expect(ersatz.gesendet.last['auftrag'], 'a1');
    await t.tap(find.byKey(const Key('reiter_2')));
    await ruhig(t);
    await t.tap(find.byKey(const Key('bestaetigen_a2')));
    expect(ersatz.gesendet.last['aktion'], 'bestaetigen');
    await t.tap(find.byKey(const Key('auftrag_neu')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('auftrag_titel')), 'Holz besorgen');
    await t.enterText(find.byKey(const Key('auftrag_lohn')), '40');
    await t.pump();
    final gebuehr = t
        .widget<Text>(find.byKey(const Key('auftrag_gebuehr')))
        .data!;
    expect(gebuehr, contains('42 Gelt'));
    expect(gebuehr, contains('2 Gelt Einstellgebühr'));
    expect(gebuehr, contains('Auftragnehmer: 40 Gelt'));
    await t.tap(find.byKey(const Key('auftrag_senden')));
    await t.pumpAndSettle();
    final m = ersatz.gesendet.last;
    expect(m['typ'], 'auftrag_einstellen');
    expect(
      [m['titel'], m['art'], m['lohn'], m['tage']],
      ['Holz besorgen', 'sonstiges', 40, 3],
    );
    // A payout of the taken order a1 (pay 80) shows the market's 2 %.
    ersatz.nachricht({
      'typ': 'geld_geaendert',
      'bar': 278.0,
      'konto': 50.0,
      'betrag': 79,
      'grund': 'auftrag:a1',
    });
    await ruhig(t);
    expect(
      find.text('Auszahlung „Dach bauen a1“: +79 Gelt · 1 Gelt Marktgebühr'),
      findsOneWidget,
    );
    await beenden(t, nivos);
  });
}
