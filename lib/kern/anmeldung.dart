import 'dart:convert';
import 'dart:io';

/// What a login returns. [geraetToken] stays empty with a coordinator without device logins.
typedef Anmeldung = ({String token, String geraetToken});

/// Login at the coordinator; the tokens are only valid for the server [serverId].
Future<Anmeldung> anmelden({
  required String koordinator,
  required String name,
  required String passwort,
  required String serverId,
}) async {
  final (status, text) = await _post(koordinator, '/konto/anmelden', {
    'name': name,
    'passwort': passwort,
    'server': 'nivo://join/$serverId',
    // Asks for a device login; the name shows up in the data access request.
    'geraet': Platform.operatingSystem,
  });
  return anmeldungAus(status, text);
}

/// A fresh token for a still valid one. Tokens live one hour.
Future<String> erneuern({
  required String koordinator,
  required String token,
}) async {
  final (status, text) = await _post(koordinator, '/konto/erneuern', {
    'token': token,
  });
  return tokenAus(status, text);
}

/// A fresh token for the device login, however old the last one is; with [server] for that
/// target (`nivo://join/<id>`, `nivo://handy/<id>` …), otherwise for the login's server.
Future<String> tokenFuerGeraet({
  required String koordinator,
  required String geraetToken,
  String server = '',
}) async {
  final (status, text) = await _post(koordinator, '/konto/geraet/token', {
    'geraet_token': geraetToken,
    if (server.isNotEmpty) 'server': server,
  });
  return tokenAus(status, text);
}

/// Redeems the pairing code from the game's QR code (`nivo://konto/<code>`): a device login
/// of this phone for the player's Nivo account, without a password.
Future<({String geraetToken, String nick})> kopplungEinloesen({
  required String koordinator,
  required String code,
}) async {
  final (status, text) = await _post(koordinator, '/konto/kopplung/einloesen', {
    'code': code,
    'geraet': 'NivOS · ${Platform.operatingSystem}',
  });
  final body = _karte(text);
  final g = body['geraet_token'];
  if (status == 200 && g is String) {
    return (geraetToken: g, nick: '${body['nick'] ?? ''}');
  }
  throw AnmeldeFehler(
    '${body['text'] ?? 'Kopplung fehlgeschlagen ($status)'}',
    status,
  );
}

/// Where the account plays right now: `{ziel, adressen, relay, name}` (`ziel` empty = nowhere).
Future<Map<String, dynamic>> ortHolen({
  required String koordinator,
  required String geraetToken,
}) async {
  final (status, text) = await _post(koordinator, '/konto/ort/holen', {
    'geraet_token': geraetToken,
  });
  final body = _karte(text);
  if (status == 200) return body;
  throw AnmeldeFehler('${body['text'] ?? 'Koordinator: $status'}', status);
}

Map<String, dynamic> _karte(String text) {
  try {
    final v = jsonDecode(text);
    return v is Map ? v.cast<String, dynamic>() : {};
  } on FormatException {
    return {};
  }
}

/// Ends the device login at the coordinator.
Future<void> geraetAbmelden({
  required String koordinator,
  required String geraetToken,
}) async {
  await _post(koordinator, '/konto/geraet/abmelden', {
    'geraet_token': geraetToken,
  });
}

Future<(int, String)> _post(
  String koordinator,
  String pfad,
  Map<String, String> daten,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final url = Uri.parse('${koordinator.replaceAll(RegExp(r'/+$'), '')}$pfad');
    final request = await client.postUrl(url);
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(daten));
    final response = await request.close().timeout(const Duration(seconds: 20));
    final text = await response.transform(utf8.decoder).join();
    return (response.statusCode, text);
  } finally {
    client.close();
  }
}

/// Both tokens of a login answer.
Anmeldung anmeldungAus(int status, String text) {
  final token = tokenAus(status, text);
  final geraet = (jsonDecode(text) as Map)['geraet_token'];
  return (token: token, geraetToken: geraet is String ? geraet : '');
}

/// The token of a coordinator answer; throws its message otherwise.
String tokenAus(int status, String text) {
  Object? body;
  try {
    body = jsonDecode(text);
  } on FormatException {
    body = null;
  }
  if (body is Map) {
    final token = body['token'];
    if (status == 200 && token is String) return token;
    final grund = body['text'] ?? body['fehler'];
    if (grund is String) throw AnmeldeFehler(grund, status);
  }
  throw AnmeldeFehler('Anmeldung fehlgeschlagen ($status)', status);
}

class AnmeldeFehler implements Exception {
  AnmeldeFehler(this.text, [this.status = 0]);
  final String text;
  final int status;

  /// The coordinator no longer accepts this login (as opposed to being unreachable).
  bool get abgelehnt => status == 401 || status == 403;

  @override
  String toString() => text;
}
