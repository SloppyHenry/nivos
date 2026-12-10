/// The home screen layout: apps and widgets on the grid, apps in the dock.
///
/// Stored in the server's `handy.anordnung` list (ids of `a-z 0-9 _ . -`): the grid entries,
/// the marker [dockMarke], then the dock. Widgets are `w.<kind>`. A list without the marker is
/// an older plain app order; it gets the default dock and widgets.
library;

const dockMarke = '_dock';
const dockPlaetze = 4;
const standardDock = ['kontakte', 'nachrichten', 'kamera', 'einstellungen'];
const standardWidgets = ['w.uhr', 'w.geld', 'w.schicht'];

/// Widget kinds: id → (name, columns of the 4-column grid).
const widgetArten = <String, (String, int)>{
  'w.uhr': ('Uhr', 4),
  'w.geld': ('Geld', 2),
  'w.schicht': ('Schicht', 2),
  'w.ruf': ('Ruf', 2),
  'w.post': ('Nachrichten', 4),
};

bool istWidget(String id) => widgetArten.containsKey(id);

/// Grid columns an entry takes.
int breite(String id) => widgetArten[id]?.$2 ?? 1;

class Anordnung {
  Anordnung(this.start, this.dock);
  final List<String> start;
  final List<String> dock;

  /// Reads the stored list; [installiert] are the installed apps this app knows.
  factory Anordnung.aus(List<String> gespeichert, List<String> installiert) {
    final marke = gespeichert.indexOf(dockMarke);
    final List<String> start;
    final List<String> dock;
    if (marke < 0) {
      dock = standardDock.where(installiert.contains).toList();
      start = [
        ...standardWidgets,
        ...gespeichert.where(
          (a) => installiert.contains(a) && !dock.contains(a),
        ),
      ];
    } else {
      dock = gespeichert
          .sublist(marke + 1)
          .where(installiert.contains)
          .take(dockPlaetze)
          .toList();
      start = gespeichert
          .sublist(0, marke)
          .where((a) => istWidget(a) || installiert.contains(a))
          .where((a) => !dock.contains(a))
          .toList();
    }
    final neu = installiert.where(
      (a) => !start.contains(a) && !dock.contains(a),
    );
    return Anordnung(_einmal([...start, ...neu]), _einmal(dock));
  }

  List<String> kodieren() => [...start, dockMarke, ...dock];

  Anordnung kopie() => Anordnung([...start], [...dock]);

  /// Moves [id] next to [ziel] (in the grid or dock). A full dock swaps.
  void schieben(String id, String ziel) {
    if (id == ziel) return;
    final zielImDock = dock.contains(ziel);
    if (zielImDock && istWidget(id)) return;
    final vonDock = dock.contains(id);
    if (zielImDock && !vonDock && dock.length >= dockPlaetze) {
      final i = start.indexOf(id);
      final j = dock.indexOf(ziel);
      start[i] = ziel;
      dock[j] = id;
      return;
    }
    final liste = zielImDock ? dock : start;
    final alt = vonDock ? dock : start;
    final von = alt.indexOf(id);
    final nach = liste.indexOf(ziel);
    alt.removeAt(von);
    liste.insert(nach, id);
  }

  /// Moves [id] to the end of the grid or the dock (if there is room).
  void ansEnde(String id, {required bool insDock}) {
    if (insDock && (istWidget(id) || dock.length >= dockPlaetze)) return;
    if (insDock && dock.contains(id)) return;
    start.remove(id);
    dock.remove(id);
    (insDock ? dock : start).add(id);
  }

  void entfernen(String id) => start.remove(id);

  void hinzufuegen(String id) {
    if (!start.contains(id)) start.insert(0, id);
  }

  /// Grid cells (column, row) of the entries in [start], filled row by row. A widget goes
  /// after the entry before it (to the next row if it does not fit); icons also fill gaps.
  List<(int, int)> plaetze([int spalten = 4]) {
    final belegt = <List<bool>>[];
    final out = <(int, int)>[];
    var ab = 0; // first cell a widget may take: row * spalten + column
    bool frei(int r, int c, int b) {
      while (belegt.length <= r) {
        belegt.add(List.filled(spalten, false));
      }
      return Iterable.generate(b, (k) => belegt[r][c + k]).every((x) => !x);
    }

    for (final id in start) {
      final b = breite(id).clamp(1, spalten);
      var zelle = b > 1 ? ab : 0;
      while (zelle % spalten + b > spalten ||
          !frei(zelle ~/ spalten, zelle % spalten, b)) {
        zelle++;
      }
      final (r, c) = (zelle ~/ spalten, zelle % spalten);
      for (var k = 0; k < b; k++) {
        belegt[r][c + k] = true;
      }
      out.add((c, r));
      ab = zelle + b > ab ? zelle + b : ab;
    }
    return out;
  }

  static List<String> _einmal(List<String> l) => l.toSet().toList();
}
