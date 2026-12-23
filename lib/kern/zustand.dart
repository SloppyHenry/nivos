import 'einrichtung_daten.dart';

/// What the app shows: the sections the server sent last (docs/companion/PROTOCOL.md of the
/// game). No game rules here; the server decides everything.
class Zustand {
  String ich = '';
  String name = '';
  int bar = 0;
  int konto = 0;
  Map<String, dynamic> leben = {};
  Map<String, dynamic> handy = {};
  Map<String, dynamic> avatar = {};
  List<Map<String, dynamic>> angebot = [];
  List<Map<String, dynamic>> jobs = [];
  List<Map<String, dynamic>> nachrichten = [];
  Map<String, dynamic> gelesen = {};
  Map<String, String> namen = {};
  List<Map<String, dynamic>> spieler = [];

  /// Orders of the market this player sees (open ones and its own), newest first.
  List<Map<String, dynamic>> markt = [];

  /// The latest money bookings of the market (escrow, fee, payouts), newest first:
  /// `{art, betrag, gebuehr, titel}`; `gebuehr` is the market's share of a payout (0 if unknown).
  List<Map<String, dynamic>> buchungen = [];

  /// City map from `stadtplan`: `{strassen, grenzen, saeulen, tarif}`; empty until asked for.
  Map<String, dynamic> plan = {};

  /// Buildings of the 3D map by part number (`gebaeude`), loaded one after another.
  Map<int, List<Map<String, dynamic>>> gebaeudeTeile = {};

  /// Number of building parts the server has, from the plan.
  int get gebaeudeAnzahlTeile => zahl(plan['gebaeude_teile']);

  /// The next part to ask for, null once all are there.
  int? get naechsterGebaeudeTeil {
    for (var i = 0; i < gebaeudeAnzahlTeile; i++) {
      if (!gebaeudeTeile.containsKey(i)) return i;
    }
    return null;
  }

  /// Own last position `{x, z, yaw, modus}` from `ort`; empty if unknown.
  Map<String, dynamic> ort = {};

  /// The route `{ziel, punkte, meter}`; empty without a goal.
  Map<String, dynamic> navi = {};

  /// Own apartment as the server prepared it for the app (`wohnung_stand`).
  Map<String, dynamic> wohnung = {};

  /// Furniture catalog, storage, own apartments and dry runs (shop and furnishing apps).
  final einrichtung = EinrichtungDaten();

  /// Property market: all buildings (`immobilien` without `haus`).
  List<Map<String, dynamic>> immobilien = [];

  /// Apartments of the building [immobilienHaus] (`immobilien` with `haus`).
  List<Map<String, dynamic>> immobilienWohnungen = [];
  String immobilienHaus = '';

  /// Taxi price to a goal `{meter, preis, ziel}` (`taxi_preis`); empty without an offer.
  Map<String, dynamic> taxiAngebot = {};

  /// The ride paid from this phone `{meter, preis, ziel}` (`taxi_los`); empty otherwise.
  Map<String, dynamic> taxiFahrt = {};

  /// The music player as the server shows it (`musik_stand`): station, track (`laeuft`), `url`,
  /// `position_ms` at [musikEmpfangen], `ausgabe` (`pc` or `handy`) …; empty without radio.
  Map<String, dynamic> musik = {};
  DateTime? musikEmpfangen;

  /// Whether the music can be heard: running, and on the PC also `hoerbar` (in a vehicle, at
  /// home or with headphones on). Servers that don't send `hoerbar` count as heard.
  bool get musikKlingt =>
      musik['spielt'] == true &&
      (musik['ausgabe'] == 'handy' || musik['hoerbar'] != false);

  /// The cinema hall the character sits in (`kino_stand`): `saal`, `film`, `position_ms` at
  /// [kinoEmpfangen], `laeuft`, `liste`, `leute` …; empty outside.
  Map<String, dynamic> kino = {};
  DateTime? kinoEmpfangen;

  bool get imKino => '${kino['saal'] ?? ''}'.isNotEmpty;

  /// Stations and tracks (`musik_katalog`), empty until asked for.
  Map<String, dynamic> musikKatalog = {};

  /// Own pets as the server prepared them for the app (`haustier_stand.tiere`:
  /// `{zeit, liste, max, vorrat}`); empty until asked for or without pets section.
  Map<String, dynamic> tiere = {};

  /// The stored section `tiere` of `zustand` (`{liste: [{id, art, name, ort, hunger,
  /// zuneigung, stand, …}]}`), shown until `haustier_stand` arrives.
  Map<String, dynamic> tiereRoh = {};

  /// Shops and vending machines (`laeden`: `{an, preis_prozent, orte, arten}`); empty until
  /// asked for or on servers without shops.
  Map<String, dynamic> laeden = {};

  /// Where the own car is, from `auto_orten` (`{x, z, yaw, geparkt, modell}`); empty otherwise.
  Map<String, dynamic> autoOrt = {};

  /// Requests whose refusal must not show as the app-wide error (by `anfrage_id`, the
  /// request type as value), e.g. optional fetches older servers do not know.
  final Map<int, String> leise = {};

  /// Refusals of [leise] requests by request type.
  final Map<String, String> fehlerZu = {};

  /// The goal that was reached last (shown once), empty otherwise.
  Map<String, dynamic> angekommen = {};
  String fehler = '';
  double _spielSekunden = 0;
  DateTime? _uhrSeit;

  /// Takes over one server message; true if something may have changed.
  bool anwenden(Map<String, dynamic> n) {
    if (einrichtung.anwenden(n)) {
      fehler = '';
      return true;
    }
    switch (n['typ']) {
      case 'zustand':
        final z = karte(n['zustand']);
        final profil = karte(z['profil']);
        name = '${profil['name'] ?? name}';
        avatar = karte(profil['avatar']);
        _geld(karte(z['geld']));
        if (z['leben'] is Map) leben = karte(z['leben']);
        if (z['handy'] is Map) handy = karte(z['handy']);
        if (z['musik'] is Map) _musik(karte(z['musik']));
        if (z['tiere'] is Map) tiereRoh = karte(z['tiere']);
        // The running route, so an app opened later shows the same as the game.
        if (z['navi'] is Map) {
          final r = karte(z['navi']);
          navi = r['punkte'] is List ? r : {};
        }
        if (z['uhr'] is Map) {
          _spielSekunden = (karte(z['uhr'])['sekunden'] as num? ?? 0)
              .toDouble();
          _uhrSeit = DateTime.now();
        }
      case 'geld_geaendert':
        _geld(n);
        _buchung(n);
      case 'leben_geaendert':
        leben = karte(n['leben']);
      case 'handy_geaendert':
        handy = karte(n['handy']);
      case 'angebot':
        angebot = liste(n['apps']);
        jobs = liste(n['jobs']);
      case 'post_stand':
        final post = karte(n['post']);
        nachrichten = liste(post['nachrichten']);
        gelesen = karte(post['gelesen']);
        karte(post['namen']).forEach((k, v) => namen[k] = '$v');
      case 'nachricht_neu':
        final m = karte(n['nachricht']);
        final mit = '${m['mit']}';
        nachrichten = [...nachrichten, m];
        namen[mit] = '${m['name'] ?? mit}';
        if (m['von'] != mit) gelesen = {...gelesen, mit: m['id']};
      case 'spieler':
        spieler = liste(n['liste']);
        for (final s in spieler) {
          namen['${s['id']}'] = '${s['name']}';
        }
      case 'markt_stand':
        markt = liste(n['auftraege']);
      case 'stadtplan':
        plan = karte(n['plan']);
        gebaeudeTeile = {};
      case 'gebaeude':
        final t = karte(n['teil']);
        gebaeudeTeile = {
          ...gebaeudeTeile,
          zahl(t['teil']): liste(t['gebaeude']),
        };
      case 'ort':
        ort = karte(n['ort']);
      case 'navi_route':
        final r = karte(n['navi']);
        navi = r['punkte'] is List ? r : {};
        angekommen = r['angekommen'] == 1 ? karte(r['ziel']) : {};
      case 'wohnung_stand':
        // Only the home the furnishing app has chosen (`adresse`, '' = where one lives).
        if ('${n['adresse'] ?? ''}' == einrichtung.adresse) {
          wohnung = karte(n['stand']);
        }
      case 'immobilien':
        if ('${n['haus']}'.isEmpty) {
          immobilien = liste(n['liste']);
        } else {
          immobilienHaus = '${n['haus']}';
          immobilienWohnungen = liste(n['liste']);
        }
      case 'musik_stand':
        _musik(karte(n['musik']));
      case 'musik_katalog':
        musikKatalog = karte(n['katalog']);
      case 'kino_stand':
        kino = karte(n['kino']);
        kinoEmpfangen = DateTime.now();
        fehlerZu.remove('kino_holen');
      case 'taxi_preis':
        taxiAngebot = karte(n['angebot']);
      case 'taxi_los':
        taxiFahrt = karte(n['fahrt'])..remove('punkte');
        taxiAngebot = {};
      case 'haustier_stand':
        tiere = karte(n['tiere']);
      case 'laeden':
        laeden = karte(n['laeden']);
        fehlerZu.remove('laeden_holen');
      case 'auto_ort':
        autoOrt = karte(n['ort']);
      case 'fehler':
        final typ = leise.remove(
          n['anfrage_id'] is num ? zahl(n['anfrage_id']) : -1,
        );
        if (typ != null) {
          fehlerZu[typ] = '${n['text']}';
          return true;
        }
        fehler = '${n['text']}';
        return true;
      default:
        return false;
    }
    fehler = '';
    return true;
  }

  void _musik(Map<String, dynamic> m) {
    musik = m;
    musikEmpfangen = DateTime.now();
  }

  /// Position of the running track in ms by this device's clock.
  int musikPosition(DateTime jetzt) {
    final pos = zahl(musik['position_ms']);
    final seit = musikEmpfangen;
    if (musik['spielt'] != true || seit == null) return pos;
    final dauer = zahl(karte(musik['laeuft'])['dauer_ms']);
    final p = pos + jetzt.difference(seit).inMilliseconds;
    return dauer > 0 && p > dauer ? dauer : p;
  }

  /// Position of the running film in ms by this device's clock.
  int kinoPosition(DateTime jetzt) {
    final pos = zahl(kino['position_ms']);
    final seit = kinoEmpfangen;
    if (kino['laeuft'] != true || seit == null) return pos;
    final dauer = zahl(karte(kino['film'])['dauer_ms']);
    final um = jetzt.difference(seit).inMilliseconds;
    final p = pos + (um < 0 ? 0 : um);
    return dauer > 0 && p > dauer ? dauer : p;
  }

  List<Map<String, dynamic>> get musikSender => liste(musikKatalog['sender']);

  /// Tracks of the catalog by id.
  Map<String, Map<String, dynamic>> get musikTitel => {
    for (final t in liste(musikKatalog['titel'])) '${t['id']}': t,
  };

  List<String> get favoriten =>
      (musik['favoriten'] as List? ?? const []).map((e) => '$e').toList();

  /// The electric car, empty without one.
  Map<String, dynamic> get auto =>
      liste(leben['fahrzeuge']).where((f) => f['typ'] == 'eauto').firstOrNull ??
      {};

  Map<String, dynamic> get ladung => karte(leben['ladung']);
  Map<String, dynamic> get tarif => karte(plan['tarif']);
  List<Map<String, dynamic>> get saeulen => liste(plan['saeulen']);

  /// Charge in Wh as it is now by this device's clock while charging (display only; the server
  /// settles), otherwise as stored.
  int whJetzt(DateTime jetzt) {
    final wh = zahl(auto['wh']);
    final l = ladung;
    if (l.isEmpty) return wh;
    final leistung = zahl(tarif['leistung_wh_s']);
    final dauer = jetzt.millisecondsSinceEpoch ~/ 1000 - zahl(l['start']);
    final geschaetzt = zahl(l['wh_start']) + leistung * (dauer < 0 ? 0 : dauer);
    final ziel = zahl(l['wh_ziel']);
    return [
      wh,
      geschaetzt < ziel ? geschaetzt : ziel,
    ].reduce((a, b) => a > b ? a : b);
  }

  /// Price in CR for [wh] at the station tariff, rounded up as the server does.
  int preis(int wh) {
    final zehntel = zahl(tarif['preis_zehntel_kwh']);
    return (wh * zehntel + 9999) ~/ 10000;
  }

  /// Pets in the app's form, each with `zeit` (Unix seconds its needs were settled at): from
  /// `haustier_stand`, else from the stored section (without rates and actions).
  List<Map<String, dynamic>> get tierListe {
    if (tiere.isNotEmpty) {
      final zeit = tiere['zeit'];
      return [
        for (final t in liste(tiere['liste'])) {...t, 'zeit': zeit},
      ];
    }
    return [
      for (final t in liste(tiereRoh['liste']))
        {
          'id': t['id'],
          'art': t['art'],
          'art_name': t['art'],
          'name': t['name'],
          'aufenthalt': t['ort'],
          'wohnt_in_wohnung': t['art'] != 'esel',
          'hunger': t['hunger'],
          'zuneigung': t['zuneigung'],
          'zeit': t['stand'],
          'seit': t['seit'],
          'aktionen': const [],
          'futter': const [],
        },
    ];
  }

  /// Shops on: the answer to `laeden_holen`, else `leben.laeden`, else assumed on.
  bool get laedenAn {
    final an = laeden['an'] ?? karte(leben['laeden'])['an'];
    return an != false;
  }

  List<Map<String, dynamic>> get ladenOrte => liste(laeden['orte']);
  List<Map<String, dynamic>> get ladenArten => liste(laeden['arten']);

  /// Ids of bought clothes and records (`leben.sammlung`).
  List<String> get sammlung => [
    for (final s in (leben['sammlung'] as List?) ?? const []) '$s',
  ];

  /// Goods of all shop kinds by id (for names of the collection).
  Map<String, Map<String, dynamic>> get waren => {
    for (final a in ladenArten)
      for (final w in liste(a['sortiment'])) '${w['id']}': w,
  };

  int get ansehen => zahl(karte(leben['ruf'])['ansehen']);
  int get strassenruf => zahl(karte(leben['ruf'])['strassenruf']);

  /// The running shift: (name, seconds left by this device's clock), or null.
  (String, int)? schicht(DateTime jetzt) {
    if (leben['schicht'] is! Map) return null;
    final s = karte(leben['schicht']);
    final rest = zahl(s['ende']) - jetzt.millisecondsSinceEpoch ~/ 1000;
    return ('${s['name']}', rest < 0 ? 0 : rest);
  }

  /// Minutes after midnight in the game: it starts at 21:00, one game minute per second.
  int spielMinute(DateTime jetzt) {
    final seit = _uhrSeit == null ? 0 : jetzt.difference(_uhrSeit!).inSeconds;
    return (21 * 60 + _spielSekunden.floor() + seit) % (24 * 60);
  }

  List<Map<String, dynamic>> get kontakte => liste(leben['kontakte']);
  List<String> get installiert => [
    for (final a in (handy['installiert'] as List?) ?? const []) '$a',
  ];
  bool gekauft(String app) =>
      ((leben['apps_gekauft'] as List?) ?? const []).contains(app);

  /// Installed apps in the player's order; new ones follow behind.
  List<String> get angeordnet {
    final da = installiert;
    final wunsch = [
      for (final a in (handy['anordnung'] as List?) ?? const [])
        if (da.contains('$a')) '$a',
    ];
    return [...wunsch, ...da.where((a) => !wunsch.contains(a))];
  }

  /// Unread messages of the conversation with [mit].
  int ungelesen(String mit) {
    final bis = (gelesen[mit] as num?) ?? 0;
    return nachrichten
        .where((m) => m['mit'] == mit && (m['id'] as num) > bis)
        .length;
  }

  static const _modelle = {
    'tasten': 'Tastenhandy',
    'smartphone': 'Smartphone',
    'falt': 'Falt-Smartphone',
  };
  static String modellName(Object? id) => _modelle[id] ?? '$id';

  List<Map<String, dynamic>> get handys => liste(leben['handys']);
  List<Map<String, dynamic>> get huellen => liste(leben['huellen']);

  /// The phone the character uses, for display only.
  String get geraet {
    for (final m in handys) {
      if (m['id'] != leben['aktives_handy']) continue;
      final h = karte(m['huelle']);
      final huelle = h.isEmpty ? '' : ' · Hülle ${h['farbe']} ${h['muster']}';
      return '${modellName(m['modell'])} · ${m['farbe']}$huelle';
    }
    return '–';
  }

  /// Posting fee in CR, taken with the escrow and not refunded (`EINSTELL_GEBUEHR` of the game).
  static const einstellGebuehr = 2;

  /// Percent of a payout the market keeps, rounded down (`AUSZAHL_PROZENT` of the game).
  static const auszahlProzent = 2;

  /// What the contractor gets of [lohn] after the market's share.
  static int nachGebuehr(int lohn) => lohn - lohn * auszahlProzent ~/ 100;

  /// Remembers a market booking; `grund` is `<art>:<order id>`.
  void _buchung(Map<String, dynamic> n) {
    final grund = '${n['grund'] ?? ''}';
    final i = grund.indexOf(':');
    if (i < 0) return;
    final art = grund.substring(0, i);
    const arten = {'treuhand', 'marktgebuehr', 'auftrag', 'auftrag_geteilt'};
    if (!arten.contains(art)) return;
    final betrag = zahl(n['betrag']);
    // The payout comes before the board without the order, so its pay is still known here.
    final a = markt.where((a) => a['id'] == grund.substring(i + 1)).firstOrNull;
    final lohn = zahl(a?['lohn']);
    // Gross share before the fee: all of the pay, or the contractor's larger half of a split
    // (the client's half comes back without a fee).
    final brutto = switch (art) {
      'auftrag' => lohn,
      'auftrag_geteilt' when betrag == nachGebuehr(lohn - lohn ~/ 2) =>
        lohn - lohn ~/ 2,
      _ => betrag,
    };
    buchungen = [
      {
        'art': art,
        'betrag': betrag,
        'gebuehr': a != null && brutto > betrag ? brutto - betrag : 0,
        'titel': a?['titel'] ?? '',
      },
      ...buchungen.take(9),
    ];
  }

  void _geld(Map<String, dynamic> geld) {
    bar = zahl(geld['bar']);
    konto = zahl(geld['konto']);
  }

  static Map<String, dynamic> karte(Object? v) =>
      v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};

  static List<Map<String, dynamic>> liste(Object? v) => [
    if (v is List)
      for (final e in v) karte(e),
  ];

  static int zahl(Object? v) => v is num ? v.toInt() : 0;
}
