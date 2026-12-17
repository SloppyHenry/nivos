import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Property market: every building of the city with apartments. Filter by location, price
/// and owner; open a building for its apartments, the free ones first, rented and owned
/// ones below. Buy from NPC owners, claim own use, rent out again or sell your own.
class ImmobilienApp extends StatefulWidget {
  const ImmobilienApp({super.key});

  @override
  State<ImmobilienApp> createState() => _ImmobilienState();
}

/// Owner filter.
enum _Besitz { alle, frei, vermietet, spieler, meine }

class _ImmobilienState extends State<ImmobilienApp> {
  String _lage = '';
  double _maxPreis = 0;
  _Besitz _besitz = _Besitz.alle;
  bool _nurHaeuser = false;
  String? _haus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.nivos.anfragen('immobilien_holen', {'haus': ''}),
    );
  }

  void _oeffnen(String haus) {
    setState(() => _haus = haus);
    context.nivos.anfragen('immobilien_holen', {'haus': haus});
  }

  void _handeln(String aktion, String adresse) {
    final n = context.nivos;
    n.anfragen('wohnung_handeln', {'aktion': aktion, 'adresse': adresse});
    n.anfragen('immobilien_holen', {'haus': _haus ?? ''});
    n.anfragen('immobilien_holen', {'haus': ''});
  }

  @override
  Widget build(BuildContext context) {
    final z = context.nivos.zustand;
    final haus = _haus;
    if (haus != null) {
      return _HausAnsicht(
        haus: z.immobilien.firstWhere(
          (h) => h['haus'] == haus,
          orElse: () => {'haus': haus},
        ),
        wohnungen: z.immobilienHaus == haus ? z.immobilienWohnungen : const [],
        fehler: z.fehler,
        zurueck: () => setState(() => _haus = null),
        handeln: _handeln,
      );
    }
    return _uebersicht(context, z);
  }

  bool _passt(Map<String, dynamic> h) {
    if (_lage.isNotEmpty && h['lage'] != _lage) return false;
    if (_nurHaeuser && Zustand.zahl(h['haus_ganz']) == 0) return false;
    final ab = Zustand.zahl(h['ab_preis']);
    if (_maxPreis > 0 && (ab == 0 || ab > _maxPreis)) return false;
    return switch (_besitz) {
      _Besitz.alle => true,
      _Besitz.frei => Zustand.zahl(h['frei']) > 0,
      _Besitz.vermietet => Zustand.zahl(h['vermietet']) > 0,
      _Besitz.spieler => Zustand.zahl(h['spieler']) > 0,
      _Besitz.meine => Zustand.zahl(h['mein']) > 0,
    };
  }

  Widget _uebersicht(BuildContext context, Zustand z) {
    final lagen = {for (final h in z.immobilien) '${h['lage']}'}.toList()
      ..sort();
    final preise = z.immobilien
        .map((h) => Zustand.zahl(h['ab_preis']))
        .toList();
    final hoechst = preise.isEmpty
        ? 0.0
        : preise.reduce((a, b) => a > b ? a : b).toDouble();
    final treffer = z.immobilien.where(_passt).toList()
      ..sort(
        (a, b) => Zustand.zahl(b['frei']).compareTo(Zustand.zahl(a['frei'])),
      );
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              DropdownButton<String>(
                key: const Key('immo_lage'),
                value: _lage,
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(context.t('Alle Lagen')),
                  ),
                  for (final l in lagen)
                    DropdownMenuItem(value: l, child: Text(l)),
                ],
                onChanged: (v) => setState(() => _lage = v ?? ''),
              ),
              FilterChip(
                key: const Key('immo_haeuser'),
                label: Text(context.t('Ganze Häuser')),
                selected: _nurHaeuser,
                onSelected: (v) => setState(() => _nurHaeuser = v),
              ),
              for (final b in _Besitz.values)
                ChoiceChip(
                  key: Key('immo_besitz_${b.name}'),
                  label: Text(context.t(_besitzText(b))),
                  selected: _besitz == b,
                  onSelected: (_) => setState(() => _besitz = b),
                ),
            ],
          ),
        ),
        if (hoechst > 0)
          ListTile(
            title: Text(
              _maxPreis == 0
                  ? context.t('Preis: egal')
                  : '${context.t('Preis bis')} ${_cr(_maxPreis.round())} CR',
            ),
            subtitle: Slider(
              key: const Key('immo_preis'),
              value: _maxPreis.clamp(0, hoechst),
              max: hoechst,
              divisions: 40,
              onChanged: (v) => setState(() => _maxPreis = v),
            ),
          ),
        if (z.immobilien.isEmpty)
          ListTile(title: Text(context.t('Lade Immobilien …'))),
        for (final h in treffer)
          ListTile(
            key: Key('immo_haus_${h['haus']}'),
            leading: _Bild(
              schluessel: '${h['schluessel'] ?? ''}',
              groesse: 56,
              mein: Zustand.zahl(h['mein']) > 0,
            ),
            title: Text('${h['modell']} · ${h['lage']}'),
            subtitle: Text(
              '${h['etagen']} ${context.t('Etagen')} · '
              '${Zustand.zahl(h['haus_ganz']) > 0 ? context.t('Ganzes Haus') : '${h['wohnungen']} ${context.t('Wohnungen')}'}\n'
              '${h['frei']} ${context.t('frei')} · ${h['vermietet']} ${context.t('vermietet')} · '
              '${h['selbst']} ${context.t('selbst bewohnt')} · ${h['spieler']} ${context.t('Spielereigentum')}'
              '${Zustand.zahl(h['ab_preis']) > 0 ? '\n${context.t('ab')} ${_cr(Zustand.zahl(h['ab_preis']).round())} CR' : ''}',
            ),
            isThreeLine: true,
            onTap: () => _oeffnen('${h['haus']}'),
          ),
      ],
    );
  }

  static String _besitzText(_Besitz b) => switch (b) {
    _Besitz.alle => 'Alle',
    _Besitz.frei => 'Frei',
    _Besitz.vermietet => 'Vermietet',
    _Besitz.spieler => 'Spielereigentum',
    _Besitz.meine => 'Meine',
  };
}

String _cr(num betrag) {
  var text = '${betrag.round()}';
  var out = '';
  while (text.length > 3) {
    out = '.${text.substring(text.length - 3)}$out';
    text = text.substring(0, text.length - 3);
  }
  return '$text$out';
}

/// One building: free apartments on top, rented and owned ones below.
class _HausAnsicht extends StatelessWidget {
  const _HausAnsicht({
    required this.haus,
    required this.wohnungen,
    required this.fehler,
    required this.zurueck,
    required this.handeln,
  });

  final Map<String, dynamic> haus;
  final List<Map<String, dynamic>> wohnungen;
  final String fehler;
  final VoidCallback zurueck;
  final void Function(String aktion, String adresse) handeln;

  @override
  Widget build(BuildContext context) {
    bool frei(Map<String, dynamic> w) =>
        w['wer'] == 'npc' && w['stand'] == 'leer';
    final oben = wohnungen.where(frei).toList();
    final unten = wohnungen.where((w) => !frei(w)).toList()
      ..sort((a, b) => _rang(a).compareTo(_rang(b)));
    return ListView(
      children: [
        ListTile(
          key: const Key('immo_zurueck'),
          leading: const Icon(Icons.arrow_back),
          title: Text('${haus['modell'] ?? ''} · ${haus['lage'] ?? ''}'),
          subtitle: Text('${haus['haus']}'),
          onTap: zurueck,
        ),
        Center(
          child: _Bild(schluessel: '${haus['schluessel'] ?? ''}', groesse: 180),
        ),
        if (fehler.isNotEmpty)
          ListTile(
            key: const Key('immo_fehler'),
            leading: const Icon(Icons.info_outline, color: Neon.pink),
            title: Text(fehler),
          ),
        if (wohnungen.isEmpty)
          ListTile(title: Text(context.t('Lade Wohnungen …'))),
        if (wohnungen.isNotEmpty)
          _kopf(context, '${context.t('Frei')} (${oben.length})'),
        for (final w in oben) _wohnung(context, w),
        if (unten.isNotEmpty)
          _kopf(
            context,
            '${context.t('Vermietet und in Eigentum')} (${unten.length})',
          ),
        for (final w in unten) _wohnung(context, w),
      ],
    );
  }

  /// Own first, then other players', then rented by NPCs, then lived in by their owners.
  static int _rang(Map<String, dynamic> w) => switch ('${w['wer']}') {
    'ich' => 0,
    'spieler' => 1,
    _ => w['stand'] == 'vermietet' ? 2 : 3,
  };

  Widget _kopf(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      text,
      style: const TextStyle(color: Neon.cyan, fontWeight: FontWeight.bold),
    ),
  );

  Widget _wohnung(BuildContext context, Map<String, dynamic> w) {
    final adresse = '${w['adresse']}';
    final wer = '${w['wer']}';
    final leute = switch (wer) {
      'ich' => switch ('${w['stand']}') {
        'vermietet' =>
          '${context.t('Deine Wohnung, vermietet an')} ${w['mieter']}',
        'kuendigung' =>
          '${context.t('Deine Wohnung')} · ${w['mieter']} ${context.t('zieht aus')}',
        'leer' => '${context.t('Deine Wohnung')} · ${context.t('leer')}',
        _ => context.t('Deine Wohnung, du wohnst hier'),
      },
      'spieler' => '${context.t('Gehört')} ${w['besitzer']}',
      _ => switch ('${w['stand']}') {
        'leer' => '${context.t('Eigentümer')}: ${w['besitzer']}',
        'vermietet' =>
          '${context.t('Mieter')}: ${w['mieter']} · ${context.t('Eigentümer')}: ${w['besitzer']}',
        _ => '${context.t('Bewohnt von')} ${w['besitzer']}',
      },
    };
    final knoepfe = <Widget>[
      if (wer == 'npc' && w['zu_verkaufen'] == true)
        TextButton(
          key: Key('immo_kaufen_$adresse'),
          onPressed: () => handeln('kaufen', adresse),
          child: Text(
            '${context.t('Kaufen')} ${_cr(Zustand.zahl(w['preis']))} CR',
          ),
        ),
      if (wer == 'ich' && w['stand'] == 'vermietet')
        TextButton(
          onPressed: () => handeln('eigenbedarf', adresse),
          child: Text(context.t('Eigenbedarf')),
        ),
      if (wer == 'ich' && w['stand'] != 'vermietet')
        TextButton(
          onPressed: () => handeln('vermieten', adresse),
          child: Text(context.t('Vermieten')),
        ),
      if (wer == 'ich')
        TextButton(
          onPressed: () => handeln('verkaufen', adresse),
          child: Text(context.t('Verkaufen')),
        ),
    ];
    return ListTile(
      key: Key('immo_wohnung_$adresse'),
      leading: Icon(
        wer == 'ich' ? Icons.home : Icons.door_front_door,
        color: wer == 'ich'
            ? Neon.gruen
            : (wer == 'spieler' ? Neon.pink : Neon.cyan),
      ),
      title: Text(
        '${w['stock'] == 0 ? context.t('Ganzes Haus') : '${w['stock']}.${w['nr']}'} · '
        '${w['name']} · ${Zustand.zahl(w['flaeche']).round()} m²',
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$leute\n${_cr(Zustand.zahl(w['preis']))} CR · '
            '${context.t('Miete')} ${w['miete']} CR/h',
          ),
          if (knoepfe.isNotEmpty) Wrap(spacing: 4, children: knoepfe),
        ],
      ),
    );
  }
}

/// Picture of a building from the street (`assets/immobilien/<group>__<model>.png`, rendered
/// by the game's `building_thumbs.gd -- --app`); an icon where none exists.
class _Bild extends StatelessWidget {
  const _Bild({
    required this.schluessel,
    required this.groesse,
    this.mein = false,
  });

  final String schluessel;
  final double groesse;
  final bool mein;

  @override
  Widget build(BuildContext context) {
    final ersatz = Icon(
      mein ? Icons.home : Icons.apartment,
      size: groesse * 0.6,
      color: mein ? Neon.gruen : Neon.cyan,
    );
    return Container(
      key: Key('immo_bild_$schluessel'),
      width: groesse,
      height: groesse,
      decoration: BoxDecoration(
        color: Neon.nebel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: mein ? Neon.gruen : Neon.dunst),
      ),
      clipBehavior: Clip.antiAlias,
      child: schluessel.isEmpty
          ? ersatz
          : Image.asset(
              'assets/immobilien/${schluessel.replaceAll('/', '__')}.png',
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => ersatz,
            ),
    );
  }
}
