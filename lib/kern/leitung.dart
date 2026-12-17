import 'dart:convert';

import '../src/rust/api/nivo.dart' as rust;
import 'anmeldung.dart' as konto;

/// What the login screen collects.
class Zugang {
  const Zugang({
    required this.code,
    required this.name,
    required this.passwort,
    this.serverPasswort = '',
  });
  final String code;
  final String name;
  final String passwort;
  final String serverPasswort;
}

/// A saved login: never the account password, only the coordinator's tokens.
class Sitzung {
  const Sitzung({
    required this.code,
    required this.name,
    required this.token,
    this.geraetToken = '',
    this.serverName = '',
    this.serverPasswort = '',
    this.ziel = '',
  });
  final String code;
  final String name;
  final String token;

  /// The long-lived login of this device; empty if the coordinator offers none.
  final String geraetToken;
  final String serverName;
  final String serverPasswort;

  /// Target of the tokens when following the Nivo account (`nivo://join/…`,
  /// `nivo://handy/…`); empty for a login by name and password.
  final String ziel;

  /// Paired with a game on a computer by its QR code (`nivo://handy/…`): no account, no
  /// tokens; the code itself is the key. Following the account, it carries a token instead.
  bool get lokal => istKopplung(code);

  Sitzung mit(String neuesToken) => Sitzung(
    code: code,
    name: name,
    token: neuesToken,
    geraetToken: geraetToken,
    serverName: serverName,
    serverPasswort: serverPasswort,
    ziel: ziel,
  );

  Map<String, String> alsMap() => {
    'ziel': ziel,
    'code': code,
    'name': name,
    'token': token,
    'geraetToken': geraetToken,
    'serverName': serverName,
    'serverPasswort': serverPasswort,
  };

  static Sitzung? aus(Map<String, dynamic> m) {
    final code = m['code'], token = m['token'];
    if (code is! String || token is! String) return null;
    if (token.isEmpty && !istKopplung(code)) return null;
    return Sitzung(
      code: code,
      token: token,
      geraetToken: '${m['geraetToken'] ?? ''}',
      name: '${m['name'] ?? ''}',
      serverName: '${m['serverName'] ?? ''}',
      serverPasswort: '${m['serverPasswort'] ?? ''}',
      ziel: '${m['ziel'] ?? ''}',
    );
  }
}

/// Prefix of the QR code that pairs the app with the Nivo account (game settings).
const kontoPraefix = 'nivo://konto/';

bool istKontoKopplung(String text) =>
    text.trim().toLowerCase().startsWith(kontoPraefix);

/// Prefix of the pairing QR code a local game shows in its settings.
const kopplungPraefix = 'nivo://handy/';

bool istKopplung(String text) =>
    text.trim().toLowerCase().startsWith(kopplungPraefix);

/// Server name shown for a paired local game.
const lokalesSpiel = 'Lokales Spiel';

/// The way to coordinator and server; tests bring their own.
abstract class Leitung {
  Future<Sitzung> anmelden(Zugang zugang);

  /// A new token; throws [konto.AnmeldeFehler].
  Future<String> erneuern(Sitzung sitzung);

  /// Ends the device login of [sitzung] at the coordinator.
  Future<void> vergessen(Sitzung sitzung);

  /// Redeems a `nivo://konto/<code>` link: the account's device login and nick.
  Future<({String geraetToken, String nick})> kontoKoppeln(String link);

  /// Where the account plays now (`{ziel, adressen, relay, name}`).
  Future<Map<String, dynamic>> ortHolen(String geraetToken);

  /// A session for the place [ort] with a fresh token from the device login.
  Future<Sitzung> sitzungFuerOrt(
    String geraetToken,
    String nick,
    Map<String, dynamic> ort,
  );

  /// Events `{"art": "offen" | "nachricht" | "zu", …}`.
  Future<Stream<Map<String, dynamic>>> verbinden(Sitzung sitzung);
  Future<void> senden(Map<String, dynamic> nachricht);
  Future<void> trennen();
}

/// Coordinator and relay; override with --dart-define for local runs.
const koordinator = String.fromEnvironment(
  'NIVO_KOORDINATOR',
  defaultValue: 'https://nivo-game.de',
);
const relay = String.fromEnvironment(
  'NIVO_RELAY',
  defaultValue: 'https://relay.nivo-game.de',
);

/// iroh through the Rust crate.
class RustLeitung implements Leitung {
  @override
  Future<Sitzung> anmelden(Zugang zugang) async {
    if (istKopplung(zugang.code)) {
      // Checks the code only; the game itself answers when connecting.
      await rust.aufloesen(
        eingabe: zugang.code.trim(),
        koordinator: koordinator,
      );
      return Sitzung(
        code: zugang.code.trim(),
        name: '',
        token: '',
        serverName: lokalesSpiel,
      );
    }
    final ziel = jsonDecode(
      await rust.aufloesen(eingabe: zugang.code, koordinator: koordinator),
    );
    final antwort = await konto.anmelden(
      koordinator: koordinator,
      name: zugang.name,
      passwort: zugang.passwort,
      serverId: '${ziel['id']}',
    );
    final info = ziel['info'];
    return Sitzung(
      code: zugang.code,
      name: zugang.name,
      token: antwort.token,
      geraetToken: antwort.geraetToken,
      serverName: info is Map ? '${info['name'] ?? ''}' : '',
      serverPasswort: zugang.serverPasswort,
    );
  }

  @override
  Future<String> erneuern(Sitzung sitzung) async =>
      sitzung.lokal && sitzung.geraetToken.isEmpty
      ? sitzung.token
      : await _erneuern(sitzung);

  Future<String> _erneuern(Sitzung sitzung) => sitzung.geraetToken.isEmpty
      ? konto.erneuern(koordinator: koordinator, token: sitzung.token)
      : konto.tokenFuerGeraet(
          koordinator: koordinator,
          geraetToken: sitzung.geraetToken,
          server: sitzung.ziel,
        );

  @override
  Future<({String geraetToken, String nick})> kontoKoppeln(String link) =>
      konto.kopplungEinloesen(
        koordinator: koordinator,
        code: link.trim().substring(kontoPraefix.length).split('?').first,
      );

  @override
  Future<Map<String, dynamic>> ortHolen(String geraetToken) =>
      konto.ortHolen(koordinator: koordinator, geraetToken: geraetToken);

  @override
  Future<Sitzung> sitzungFuerOrt(
    String geraetToken,
    String nick,
    Map<String, dynamic> ort,
  ) async {
    final ziel = '${ort['ziel'] ?? ''}';
    final code = codeFuerOrt(ort);
    if (code.isEmpty) {
      throw konto.AnmeldeFehler(
        'Dieses Spiel ist für die App nicht erreichbar (kein Fernzugang).',
      );
    }
    final token = await konto.tokenFuerGeraet(
      koordinator: koordinator,
      geraetToken: geraetToken,
      server: ziel,
    );
    return Sitzung(
      code: code,
      name: nick,
      token: token,
      geraetToken: geraetToken,
      serverName: '${ort['name'] ?? ''}',
      ziel: ziel,
    );
  }

  @override
  Future<void> vergessen(Sitzung sitzung) async {
    if (sitzung.lokal || sitzung.geraetToken.isEmpty) return;
    await konto.geraetAbmelden(
      koordinator: koordinator,
      geraetToken: sitzung.geraetToken,
    );
  }

  @override
  Future<Stream<Map<String, dynamic>>> verbinden(Sitzung sitzung) async => rust
      .verbinden(
        eingabe: sitzung.code,
        koordinator: koordinator,
        relay: relay,
        passwort: sitzung.serverPasswort,
        token: sitzung.token,
      )
      .map((text) => (jsonDecode(text) as Map).cast<String, dynamic>());

  @override
  Future<void> senden(Map<String, dynamic> nachricht) async {
    await rust.senden(text: jsonEncode(nachricht));
  }

  @override
  Future<void> trennen() => rust.trennen();
}

/// What the app connects to for a place of the account: the server ID link or a local
/// game's phone endpoint (without key: the token lets the phone in); "" if unreachable.
String codeFuerOrt(Map<String, dynamic> ort) {
  final ziel = '${ort['ziel'] ?? ''}';
  if (ziel.startsWith('nivo://join/')) return ziel;
  if (!istKopplung(ziel)) return '';
  final teile = <String>[];
  final r = '${ort['relay'] ?? ''}';
  if (r.isNotEmpty) teile.add('r=$r');
  final a = ort['adressen'];
  if (a is List && a.isNotEmpty) teile.add('a=${a.join(',')}');
  return teile.isEmpty ? ziel : '$ziel?${teile.join('&')}';
}
