import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small encrypted store of this device: Keychain on Apple, Keystore on Android.
abstract class Tresor {
  Future<Map<String, dynamic>> lesen(String fach);
  Future<void> schreiben(String fach, Map<String, dynamic> daten);
  Future<void> loeschen(String fach);
}

class SichererTresor implements Tresor {
  static const _speicher = FlutterSecureStorage(
    // The data protection keychain needs a signed app with an entitlement.
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  @override
  Future<Map<String, dynamic>> lesen(String fach) async {
    try {
      final text = await _speicher.read(key: fach);
      final daten = text == null ? null : jsonDecode(text);
      return daten is Map ? daten.cast<String, dynamic>() : {};
    } catch (_) {
      // An unreadable store means logging in again, nothing worse.
      return {};
    }
  }

  @override
  Future<void> schreiben(String fach, Map<String, dynamic> daten) async {
    try {
      await _speicher.write(key: fach, value: jsonEncode(daten));
    } catch (_) {}
  }

  @override
  Future<void> loeschen(String fach) async {
    try {
      await _speicher.delete(key: fach);
    } catch (_) {}
  }
}

/// Keeps everything in memory (tests, screenshots).
class MerkTresor implements Tresor {
  final Map<String, Map<String, dynamic>> faecher = {};

  @override
  Future<Map<String, dynamic>> lesen(String fach) async => faecher[fach] ?? {};

  @override
  Future<void> schreiben(String fach, Map<String, dynamic> daten) async =>
      faecher[fach] = daten;

  @override
  Future<void> loeschen(String fach) async => faecher.remove(fach);
}
