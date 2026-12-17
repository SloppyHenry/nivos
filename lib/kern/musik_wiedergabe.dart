import 'zustand.dart';

/// Plays the player's music on this phone when it took over from the PC ("Auf diesem Handy").
/// What plays and where is decided by the server (`musik_stand`); this only follows it.
abstract class MusikWiedergabe {
  /// True while this phone is the one that plays.
  bool get hier;

  /// This phone takes over (true) or hands back (false); the server is told separately.
  set hier(bool an);

  /// Follows the latest state: loads the track, seeks to the position, pauses.
  void abgleichen(Zustand z);

  Future<void> stoppen();
}

/// For tests and devices without sound: remembers the wish, plays nothing.
class StummeWiedergabe implements MusikWiedergabe {
  @override
  bool hier = false;

  /// The URL that would be playing now, empty if none.
  String url = '';

  @override
  void abgleichen(Zustand z) {
    if (z.musik['ausgabe'] != 'handy') hier = false;
    url = hier && z.musik['spielt'] == true ? '${z.musik['url'] ?? ''}' : '';
  }

  @override
  Future<void> stoppen() async {
    hier = false;
    url = '';
  }
}
