import 'dart:async';

import 'package:flutter/foundation.dart';

import '../os/texte.dart' show uebersetzen;
import '../os/umgebung.dart' show geldText;

import 'anmeldung.dart';
import 'geteilt.dart';
import 'leitung.dart';
import 'musik_wiedergabe.dart';
import 'tresor.dart';
import 'zustand.dart';

/// How often an open app repeats its status; the server gives up after 30 s.
const statusTakt = Duration(seconds: 10);

/// Tokens live one hour; renewed well before that.
const erneuerTakt = Duration(minutes: 20);

/// How often the app asks the coordinator where the account plays.
const ortTakt = Duration(seconds: 5);

/// Shown while the paired account is in no game.
const keinSpiel =
    'Kein Spiel aktiv. Starte Nivo City und melde dich an, die App verbindet sich dann.';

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

  /// Paired with the Nivo account (`{geraetToken, nick}`): the app follows the player into
  /// whatever game the account is in. Empty with a login by name or a key pairing.
  Map<String, dynamic> konto = {};
  String _ziel = '';
  Timer? _ort;
  bool _fragt = false;

  StreamSubscription<Map<String, dynamic>>? _abo;
  Timer? _neu, _status, _erneuern;
  int _versuch = 0;
  int _anfrage = 0;
  int _lauf = 0;
  bool _vorne = true;

  Future<void> starten() async {
    final geraet = await tresor.lesen('geraet');
    sperrbildschirm = geraet['sperrbildschirm'] != false;
    konto = await tresor.lesen('konto');
    if (gekoppelt) {
      eingerichtet = true;
      meldung = keinSpiel;
      _folgen();
      notifyListeners();
      return;
    }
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

  /// True while the app follows the Nivo account.
  bool get gekoppelt => '${konto['geraetToken'] ?? ''}'.isNotEmpty;

  /// Signs in by a QR code from the game: first choice the Nivo account
  /// (`nivo://konto/…`), otherwise a local game's key (`nivo://handy/…`, without internet).
  /// An existing login is replaced.
  Future<void> koppeln(String link) async {
    if (istKontoKopplung(link)) return _kontoKoppeln(link);
    if (sitzung != null || gekoppelt) await abmelden();
    await anmelden(Zugang(code: link.trim(), name: '', passwort: ''));
  }

  Future<void> _kontoKoppeln(String link) async {
    if (sitzung != null || gekoppelt) await abmelden();
    wartet = true;
    meldung = '';
    notifyListeners();
    try {
      final k = await leitung.kontoKoppeln(link);
      konto = {'geraetToken': k.geraetToken, 'nick': k.nick};
      await tresor.schreiben('konto', konto);
      eingerichtet = true;
      wartet = false;
      meldung = keinSpiel;
      _folgen();
    } catch (e) {
      wartet = false;
      meldung = '$e';
    }
    notifyListeners();
  }

  /// Asks the coordinator regularly where the account plays and switches over.
  void _folgen() {
    _ort?.cancel();
    _ort = Timer.periodic(ortTakt, (_) => _ortPruefen());
    _ortPruefen();
  }

  Future<void> _ortPruefen() async {
    if (!gekoppelt || _fragt || !_vorne && online) return;
    _fragt = true;
    try {
      final g = '${konto['geraetToken']}';
      final ort = await leitung.ortHolen(g);
      final ziel = '${ort['ziel'] ?? ''}';
      if (ziel == _ziel) return;
      _ziel = ziel;
      if (ziel.isEmpty) return _ohneSpiel();
      sitzung = await leitung.sitzungFuerOrt(g, '${konto['nick'] ?? ''}', ort);
      zustand = Zustand();
      _versuch = 0;
      await _verbinden();
    } on AnmeldeFehler catch (e) {
      if (e.status == 401) await abmelden('Bitte neu koppeln: ${e.text}');
      if (e.status == 0) {
        meldung = e.text;
        notifyListeners();
      }
    } catch (_) {
      // Coordinator unreachable: ask again on the next round.
    } finally {
      _fragt = false;
    }
  }

  /// The account left its game: disconnect and wait for the next one.
  void _ohneSpiel() {
    _lauf++;
    _stoppen();
    sitzung = null;
    online = false;
    wartet = false;
    meldung = keinSpiel;
    unawaited(musik.stoppen());
    unawaited(_abo?.cancel());
    unawaited(leitung.trennen());
    notifyListeners();
  }

  /// Forgets the saved login on this device.
  Future<void> abmelden([String grund = '']) async {
    _lauf++;
    _stoppen();
    _ort?.cancel();
    _ziel = '';
    if (gekoppelt) {
      _vergessen(
        Sitzung(
          code: '',
          name: '',
          token: '',
          geraetToken: '${konto['geraetToken']}',
        ),
      );
      konto = {};
      await tresor.loeschen('konto');
    } else {
      _vergessen(sitzung);
    }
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

  /// Sends a request; the server's answer arrives as events. Returns its `anfrage_id`.
  int anfragen(String typ, [Map<String, Object?> felder = const {}]) {
    final id = ++_anfrage;
    leitung
        .senden({'typ': typ, 'anfrage_id': id, 'spieler_id': '', ...felder})
        // A lost connection reports itself through the event stream.
        .catchError((Object _) {});
    return id;
  }

  /// A request whose refusal lands in [Zustand.fehlerZu] instead of the app-wide error, for
  /// fetches an older server may not know.
  void leiseAnfragen(String typ, [Map<String, Object?> felder = const {}]) {
    zustand.leise[anfragen(typ, felder)] = typ;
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

  /// An app wants another one opened (e.g. the furnishing app the shop); the shell takes it.
  String? appWunsch;

  void appOeffnen(String app) {
    appWunsch = app;
    notifyListeners();
  }

  /// A shared video waiting for "show now" or "add to playlist" in the cinema app.
  GeteiltesVideo? geteilt;

  /// Takes over a shared text and opens the cinema app; false without a YouTube link.
  bool teilen(String text, [String betreff = '']) {
    final video = GeteiltesVideo.aus(text, betreff);
    if (video == null) return false;
    geteilt = video;
    appWunsch = 'kino';
    _geteiltPruefen();
    notifyListeners();
    return true;
  }

  void geteiltWeg() {
    geteilt = null;
    notifyListeners();
  }

  /// Older servers have no cinema: says so instead of waiting for it.
  void _geteiltPruefen() {
    final da = zustand.installiert;
    if (geteilt == null || da.isEmpty || da.contains('kino')) return;
    geteilt = null;
    appWunsch = null;
    const text = 'Dieser Server hat kein Kino.';
    final sprache = '${zustand.handy['sprache'] ?? 'de'}';
    banner = Meldung(
      'kino',
      uebersetzen(sprache, 'Kino'),
      uebersetzen(sprache, text),
      jetzt(),
    );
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
          if (n['typ'] == 'zustand') _geteiltPruefen();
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
    if (gekoppelt) {
      // Following the account: retry while the coordinator still names this game.
      _neu = Timer(wartezeit(_versuch++), _verbinden);
    } else if (!eingerichtet ||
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
      final sprache = '${zustand.handy['sprache'] ?? 'de'}';
      neu = Meldung(
        'status',
        'Geld',
        '+${geldText(sprache, Zustand.zahl(n['betrag']))}',
        jetzt(),
      );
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
    _ort?.cancel();
    _abo?.cancel();
    super.dispose();
  }
}
