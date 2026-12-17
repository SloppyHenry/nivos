import 'dart:async';

import 'package:flutter/foundation.dart';

import 'anmeldung.dart';
import 'leitung.dart';
import 'musik_wiedergabe.dart';
import 'tresor.dart';
import 'zustand.dart';

/// How often an open app repeats its status; the server gives up after 30 s.
const statusTakt = Duration(seconds: 10);

/// Tokens live one hour; renewed well before that.
const erneuerTakt = Duration(minutes: 20);

/// Start of the game's answer to an outdated pairing key.
const kopplungUngueltig = 'Kopplung ungültig';

/// Waiting time before reconnect attempt [versuch] (0, 1, 2 …).
Duration wartezeit(int versuch) =>
    Duration(seconds: versuch >= 6 ? 60 : 1 << versuch);

class Meldung {
  Meldung(this.app, this.titel, this.text, this.zeit);
  final String app;
  final String titel;
  final String text;
  final DateTime zeit;
}

/// The heart of the app: login, connection with reconnect, server state, notifications.
class Nivos extends ChangeNotifier {
  Nivos(
    this.leitung,
    this.tresor, {
    DateTime Function()? uhr,
    MusikWiedergabe? musik,
  }) : jetzt = uhr ?? DateTime.now,
       musik = musik ?? StummeWiedergabe();

  final Leitung leitung;
  final Tresor tresor;
  final DateTime Function() jetzt;

  /// Plays the music on this phone once it takes over from the PC.
  final MusikWiedergabe musik;

  Zustand zustand = Zustand();
  Sitzung? sitzung;

  /// True once the server has been reached with this login; the phone stays usable then.
  bool eingerichtet = false;
  bool online = false;
  bool wartet = false;
  String meldung = '';
  final List<Meldung> meldungen = [];
  Meldung? banner;

  /// Settings of this device only.
  bool sperrbildschirm = true;

  StreamSubscription<Map<String, dynamic>>? _abo;
  Timer? _neu, _status, _erneuern;
  int _versuch = 0;
  int _anfrage = 0;
  int _lauf = 0;
  bool _vorne = true;

  Future<void> starten() async {
    final geraet = await tresor.lesen('geraet');
    sperrbildschirm = geraet['sperrbildschirm'] != false;
    sitzung = Sitzung.aus(await tresor.lesen('sitzung'));
    if (sitzung != null) {
      eingerichtet = true;
      await _verbinden();
    }
    notifyListeners();
  }

  Future<void> anmelden(Zugang zugang) async {
    wartet = true;
    meldung = '';
    zustand = Zustand();
    notifyListeners();
    try {
      sitzung = await leitung.anmelden(zugang);
      await _speichern();
      await _verbinden();
    } catch (e) {
      sitzung = null;
      wartet = false;
      meldung = '$e';
      notifyListeners();
    }
  }

  /// Signs in to a local game by its pairing code (QR in the game's settings); an
  /// existing login is replaced.
  Future<void> koppeln(String link) async {
    if (sitzung != null) await abmelden();
    await anmelden(Zugang(code: link.trim(), name: '', passwort: ''));
  }

  /// Forgets the saved login on this device.
  Future<void> abmelden([String grund = '']) async {
    _lauf++;
    _stoppen();
    _vergessen(sitzung);
    sitzung = null;
    eingerichtet = false;
    online = false;
    wartet = false;
    meldung = grund;
    zustand = Zustand();
    meldungen.clear();
    banner = null;
    await tresor.loeschen('sitzung');
    unawaited(musik.stoppen());
    unawaited(_abo?.cancel());
    notifyListeners();
    await leitung.trennen();
  }

  Future<void> sperrbildschirmSetzen(bool an) async {
    sperrbildschirm = an;
    notifyListeners();
    await tresor.schreiben('geraet', {'sperrbildschirm': an});
  }

  /// Sends a request; the server's answer arrives as events.
  void anfragen(String typ, [Map<String, Object?> felder = const {}]) {
    leitung
        .senden({
          'typ': typ,
          'anfrage_id': ++_anfrage,
          'spieler_id': '',
          ...felder,
        })
        // A lost connection reports itself through the event stream.
        .catchError((Object _) {});
  }

  void einstellen(String schluessel, Object? wert) =>
      anfragen('handy_aendern', {
        'aenderung': {schluessel: wert},
      });

  /// Foreground or not; the game shows the phone while it is.
  void sichtbar(bool vorne) {
    if (vorne == _vorne) return;
    _vorne = vorne;
    if (online) _statusMelden();
    if (vorne && !online && sitzung != null) {
      _versuch = 0;
      _neu?.cancel();
      _verbinden();
    }
  }

  void bannerWeg() {
    banner = null;
    notifyListeners();
  }

  void meldungenLeeren() {
    meldungen.clear();
    banner = null;
    notifyListeners();
  }

  bool ruhezeit() {
    final r = Zustand.karte(zustand.handy['ruhezeiten']);
    if (r['an'] != true) return false;
    final t = jetzt();
    final m = t.hour * 60 + t.minute;
    final von = Zustand.zahl(r['von']), bis = Zustand.zahl(r['bis']);
    return von <= bis ? m >= von && m < bis : m >= von || m < bis;
  }

  /// Ends the device login at the coordinator, as far as it is reachable. Without it the
  /// login runs out there after 90 days; this device has forgotten it either way.
  void _vergessen(Sitzung? alt) {
    if (alt == null || alt.lokal) return;
    unawaited(leitung.vergessen(alt).catchError((Object _) {}));
  }

  Future<void> _speichern() => tresor.schreiben('sitzung', sitzung!.alsMap());

  /// A fresh token; false if the login is no longer accepted.
  Future<bool> _tokenErneuern() async {
    final alt = sitzung;
    if (alt == null) return false;
    try {
      final token = await leitung.erneuern(alt);
      if (sitzung != alt) return true;
      sitzung = alt.mit(token);
      await _speichern();
    } on AnmeldeFehler catch (e) {
      if (e.abgelehnt) {
        await abmelden('Bitte neu anmelden: ${e.text}');
        return false;
      }
    } catch (_) {
      // Coordinator unreachable: try with the token we have.
    }
    return true;
  }

  Future<void> _verbinden() async {
    final lauf = ++_lauf;
    wartet = true;
    notifyListeners();
    if (!await _tokenErneuern() || lauf != _lauf) return;
    try {
      unawaited(_abo?.cancel());
      final ereignisse = await leitung.verbinden(sitzung!);
      if (lauf != _lauf) return;
      _abo = ereignisse.listen(
        (e) => _ereignis(lauf, e),
        onError: (Object e) => _getrennt(lauf, '$e'),
      );
    } catch (e) {
      _getrennt(lauf, '$e');
    }
  }

  void _ereignis(int lauf, Map<String, dynamic> e) {
    if (lauf != _lauf) return;
    switch (e['art']) {
      case 'offen':
        online = true;
        eingerichtet = true;
        wartet = false;
        meldung = '';
        _versuch = 0;
        zustand.ich = '${e['konto'] ?? ''}';
        _statusMelden();
        _erneuern?.cancel();
        _erneuern = Timer.periodic(erneuerTakt, (_) => _tokenErneuern());
        notifyListeners();
      case 'nachricht':
        if (e['nachricht'] is Map) {
          final n = Zustand.karte(e['nachricht']);
          _benachrichtigen(n);
          if (zustand.anwenden(n)) notifyListeners();
          if (n['typ'] == 'musik_stand' || n['typ'] == 'zustand') {
            musik.abgleichen(zustand);
          }
        }
      case 'zu':
        _getrennt(lauf, '${e['grund']}');
    }
  }

  void _getrennt(int lauf, String grund) {
    if (lauf != _lauf) return;
    _stoppen();
    online = false;
    wartet = false;
    meldung = grund;
    // A login that never reached a server goes back to the form, and so does a pairing
    // the game no longer accepts (new code there).
    if (!eingerichtet ||
        sitzung?.lokal == true && grund.startsWith(kopplungUngueltig)) {
      _vergessen(sitzung);
      sitzung = null;
      eingerichtet = false;
      zustand = Zustand();
      tresor.loeschen('sitzung');
    } else {
      _neu = Timer(wartezeit(_versuch++), _verbinden);
    }
    notifyListeners();
  }

  void _stoppen() {
    _neu?.cancel();
    _status?.cancel();
    _erneuern?.cancel();
  }

  void _statusMelden() {
    _status?.cancel();
    anfragen('handy_status', {'offen': _vorne ? 1 : 0});
    if (_vorne) {
      _status = Timer.periodic(
        statusTakt,
        (_) => anfragen('handy_status', {'offen': 1}),
      );
    }
  }

  void _benachrichtigen(Map<String, dynamic> n) {
    Meldung? neu;
    if (n['typ'] == 'nachricht_neu') {
      final m = Zustand.karte(n['nachricht']);
      if (m['von'] == m['mit']) {
        neu = Meldung(
          m['mit'] == 'markt' ? 'auftraege' : 'nachrichten',
          '${m['name'] ?? m['mit']}',
          '${m['text']}',
          jetzt(),
        );
      }
    } else if (n['typ'] == 'geld_geaendert' && Zustand.zahl(n['betrag']) > 0) {
      neu = Meldung('status', 'Geld', '+${n['betrag']} CR', jetzt());
    }
    if (neu == null) return;
    final je = Zustand.karte(zustand.handy['benachrichtigungen']);
    if (je[neu.app] == false) return;
    meldungen.insert(0, neu);
    if (meldungen.length > 30) meldungen.removeLast();
    if (!ruhezeit()) banner = neu;
  }

  @override
  void dispose() {
    _lauf++;
    _stoppen();
    _abo?.cancel();
    super.dispose();
  }
}
