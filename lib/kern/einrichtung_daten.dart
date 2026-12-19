import 'zustand.dart';

/// What the shop app and the furnishing app show (docs/companion/PROTOCOL.md of the game):
/// the furniture catalog of the online way, the own furniture storage, the own apartments
/// and the last dry run. No rules here; the server checks every step.
class EinrichtungDaten {
  /// `{angebote, max_menge, farben, lager}` from `moebel_katalog`; empty until asked for.
  Map<String, dynamic> katalog = {};

  /// The own storage `[{teil, farbe, anzahl, …}]`; names and sizes come with the catalog.
  List<Map<String, dynamic>> lager = [];

  /// The own apartments `[{adresse, name, typ, stand, einrichtbar}]` (`wohnungen_liste`).
  List<Map<String, dynamic>> wohnungen = [];

  /// The home being furnished: `''` the one the player lives in, else a bought apartment.
  String adresse = '';

  /// Who rings at the own door now (`besuch_stand` "klingelt"): `[{besucher, besucher_name}]`.
  List<Map<String, dynamic>> klingeln = [];

  /// Last visit news (`besuch_stand.besuch`).
  Map<String, dynamic> besuch = {};

  /// Answer to the last `wohnung_pruefen`: `{fehler, kosten, erstattung}`.
  Map<String, dynamic> pruefung = {};

  /// Pieces in the storage by part (any colour).
  int bestand(String teil) => lager
      .where((p) => p['teil'] == teil)
      .fold(0, (n, p) => n + Zustand.zahl(p['anzahl']));

  /// Takes over one server message; true if it was one of these.
  bool anwenden(Map<String, dynamic> n) {
    switch (n['typ']) {
      case 'moebel_katalog':
        katalog = Zustand.karte(n['katalog']);
        lager = Zustand.liste(katalog['lager']);
      case 'wohnungen_liste':
        wohnungen = Zustand.liste(n['liste']);
      case 'besuch_stand':
        besuch = Zustand.karte(n['besuch']);
        final wer = '${besuch['besucher']}';
        klingeln.removeWhere((k) => k['besucher'] == wer);
        if (besuch['ergebnis'] == 'klingelt') klingeln = [...klingeln, besuch];
      case 'wohnung_pruefung':
        pruefung = Zustand.karte(n['ergebnis']);
      case 'wohnung_stand':
        if (n['lager'] is List) _lager(Zustand.liste(n['lager']));
        return false;
      default:
        return false;
    }
    return true;
  }

  /// A storage from `wohnung_stand` has no names: keep those the catalog brought.
  void _lager(List<Map<String, dynamic>> neu) {
    final bekannt = {for (final p in lager) '${p['teil']}': p};
    lager = [
      for (final p in neu) {...?bekannt['${p['teil']}'], ...p},
    ];
  }
}
