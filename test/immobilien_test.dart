import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_test.dart' show beenden, oeffnen, ruhig, starten;
import 'hilfe/ersatz.dart';

const _haus = 'hochhaeuser/mt_wohn@10,20';

Map<String, dynamic> _wohnung(int nr, String wer, String stand) => {
  'adresse': '$_haus#3.$nr',
  'stock': 3,
  'nr': nr,
  'name': '2-Zimmer-Stadtwohnung',
  'flaeche': 48,
  'preis': 2400,
  'miete': 8,
  'besitzer': 'Nordlicht Wohnbau GmbH',
  'mieter': stand == 'vermietet' ? 'Mira Brandt' : '',
  'stand': stand,
  'wer': wer,
  'zu_verkaufen': wer == 'npc' && stand != 'selbst',
};

void main() {
  testWidgets('market: filter buildings, free flats first, buy one', (t) async {
    final (ersatz, nivos) = await starten(t);
    ersatz.nachricht({
      'typ': 'handy_geaendert',
      'handy': handy({
        'installiert': ['einstellungen', 'status', 'store', 'immobilien'],
      }),
    });
    await ruhig(t);
    await oeffnen(t, 'immobilien');
    expect(ersatz.typen(), contains('immobilien_holen'));
    ersatz.nachricht({
      'typ': 'immobilien',
      'haus': '',
      'liste': [
        {
          'haus': _haus,
          'modell': 'Mt Wohn',
          'schluessel': 'hochhaeuser/mt_wohn',
          'lage': 'Hochhausviertel',
          'etagen': 28,
          'wohnungen': 112,
          'frei': 1,
          'vermietet': 1,
          'selbst': 0,
          'spieler': 0,
          'mein': 0,
          'ab_preis': 2400,
        },
        {
          'haus': 'slums/h@0,0',
          'modell': 'H',
          'lage': 'Slums',
          'etagen': 2,
          'wohnungen': 1,
          'frei': 0,
          'vermietet': 0,
          'selbst': 1,
          'spieler': 0,
          'mein': 0,
          'ab_preis': 0,
        },
      ],
    });
    await ruhig(t);
    expect(find.byKey(const Key('immo_haus_slums/h@0,0')), findsOneWidget);
    expect(
      find.byKey(const Key('immo_bild_hochhaeuser/mt_wohn')),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('immo_haeuser')));
    await ruhig(t);
    expect(find.byKey(const Key('immo_haus_$_haus')), findsNothing);
    await t.tap(find.byKey(const Key('immo_haeuser')));
    await ruhig(t);
    await t.tap(find.byKey(const Key('immo_besitz_frei')));
    await ruhig(t);
    expect(find.byKey(const Key('immo_haus_slums/h@0,0')), findsNothing);
    await t.tap(find.byKey(const Key('immo_haus_$_haus')));
    await ruhig(t);
    ersatz.nachricht({
      'typ': 'immobilien',
      'haus': _haus,
      'liste': [_wohnung(1, 'npc', 'vermietet'), _wohnung(2, 'npc', 'leer')],
    });
    await ruhig(t);
    final frei = t
        .getTopLeft(find.byKey(const Key('immo_wohnung_$_haus#3.2')))
        .dy;
    final vermietet = t
        .getTopLeft(find.byKey(const Key('immo_wohnung_$_haus#3.1')))
        .dy;
    expect(frei < vermietet, isTrue, reason: 'free flats on top');
    await t.tap(find.byKey(const Key('immo_kaufen_$_haus#3.2')));
    final kauf = ersatz.gesendet.firstWhere(
      (m) => m['typ'] == 'wohnung_handeln',
    );
    expect([kauf['aktion'], kauf['adresse']], ['kaufen', '$_haus#3.2']);
    await beenden(t, nivos);
  });
}
