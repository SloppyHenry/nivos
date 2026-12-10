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
  String fehler = '';
  double _spielSekunden = 0;
  DateTime? _uhrSeit;

  /// Takes over one server message; true if something may have changed.
  bool anwenden(Map<String, dynamic> n) {
    switch (n['typ']) {
      case 'zustand':
        final z = karte(n['zustand']);
        final profil = karte(z['profil']);
        name = '${profil['name'] ?? name}';
        avatar = karte(profil['avatar']);
        _geld(karte(z['geld']));
        if (z['leben'] is Map) leben = karte(z['leben']);
        if (z['handy'] is Map) handy = karte(z['handy']);
        if (z['uhr'] is Map) {
          _spielSekunden = (karte(z['uhr'])['sekunden'] as num? ?? 0)
              .toDouble();
          _uhrSeit = DateTime.now();
        }
      case 'geld_geaendert':
        _geld(n);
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
      case 'fehler':
        fehler = '${n['text']}';
        return true;
      default:
        return false;
    }
    fehler = '';
    return true;
  }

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
