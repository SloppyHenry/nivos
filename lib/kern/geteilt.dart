import 'package:flutter/services.dart';

/// A YouTube video another app handed to the phone ("Share → NivOS"). Whether the link is a
/// valid video is decided by the server; here it is only found in the shared text.
class GeteiltesVideo {
  const GeteiltesVideo(this.link, this.titel);
  final String link;
  final String titel;

  static final _link = RegExp(
    r'(?:https?://)?(?:[a-z]+\.)?(?:youtube(?:-nocookie)?\.com|youtu\.be)/\S+',
    caseSensitive: false,
  );

  /// YouTube wraps the title in the subject: `Watch "Title" on YouTube`.
  static final _betreff = RegExp(r'^[^"„“]{0,24}["„“](.+)["“”].{0,24}$');

  /// The video in a shared [text] with its [betreff] (subject); null without a YouTube link.
  static GeteiltesVideo? aus(String text, [String betreff = '']) {
    final link = _link.firstMatch(text)?.group(0);
    if (link == null) return null;
    final roh = betreff.trim();
    return GeteiltesVideo(link, _betreff.firstMatch(roh)?.group(1) ?? roh);
  }
}

/// Texts shared with this app on Android (`MainActivity.kt`); other systems never send any.
class TeilenKanal {
  static const _kanal = MethodChannel('nivos/teilen');

  /// Calls [nehmen] with text and subject, also for the share that started the app.
  static Future<void> hoeren(void Function(String, String) nehmen) async {
    void weiter(Object? roh) {
      if (roh is Map) nehmen('${roh['text'] ?? ''}', '${roh['betreff'] ?? ''}');
    }

    _kanal.setMethodCallHandler((ruf) async {
      if (ruf.method == 'geteilt') weiter(ruf.arguments);
    });
    try {
      weiter(await _kanal.invokeMethod<Object?>('abholen'));
    } on MissingPluginException {
      // No sharing on this system: the link can be pasted in the app.
    }
  }
}
