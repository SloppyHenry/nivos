import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import 'musik_wiedergabe.dart';
import 'zustand.dart';

/// Streams the running track from the music server (`url` of `musik_stand`) and keeps it at
/// the position the server reports, like the PC does.
class StreamWiedergabe implements MusikWiedergabe {
  StreamWiedergabe() {
    AudioSession.instance.then(
      (s) => s.configure(const AudioSessionConfiguration.music()),
    );
  }

  /// Further apart than this, the running track is moved to the reported position.
  static const abweichung = Duration(milliseconds: 1500);

  final AudioPlayer _player = AudioPlayer();
  String _url = '';
  Future<void> _reihe = Future.value();

  @override
  bool hier = false;

  @override
  void abgleichen(Zustand z) {
    if (z.musik['ausgabe'] != 'handy') hier = false;
    // One after another: a fast series of changes must not overtake itself.
    _reihe = _reihe.then((_) => _folgen(z)).catchError((Object _) {});
  }

  Future<void> _folgen(Zustand z) async {
    final m = z.musik;
    final url = '${m['url'] ?? ''}';
    if (!hier || m['spielt'] != true || url.isEmpty) {
      await _player.pause();
      return;
    }
    await _player.setVolume(Zustand.zahl(m['lautstaerke']) / 100.0);
    final soll = Duration(milliseconds: z.musikPosition(DateTime.now()));
    if (url != _url) {
      _url = url;
      await _player.setUrl(url);
      await _player.seek(soll);
    } else if ((_player.position - soll).abs() > abweichung) {
      await _player.seek(soll);
    }
    if (!_player.playing) unawaited(_player.play());
  }

  @override
  Future<void> stoppen() async {
    hier = false;
    _url = '';
    await _player.stop();
  }
}
