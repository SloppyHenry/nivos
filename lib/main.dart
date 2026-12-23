import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'apps/gesicht_kamera.dart';
import 'kern/geteilt.dart';
import 'kern/leitung.dart';
import 'kern/musik_spieler.dart';
import 'kern/nivos.dart';
import 'kern/tresor.dart';
import 'src/rust/frb_generated.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  final nivos = Nivos(
    RustLeitung(),
    SichererTresor(),
    musik: StreamWiedergabe(),
  );
  runApp(NivosApp(nivos: nivos, mimik: KameraMimik()));
  _kopplungsLinks(nivos);
  TeilenKanal.hoeren((text, betreff) => nivos.teilen(text, betreff));
}

/// The phone's own camera opens `nivo://konto/…` (pairing with the Nivo account) and
/// `nivo://handy/…` (key pairing of a game without internet) in this app.
void _kopplungsLinks(Nivos nivos) {
  void oeffnen(Uri uri) {
    final text = uri.toString();
    final passt = istKontoKopplung(text) || istKopplung(text);
    if (passt && nivos.sitzung?.code != text) nivos.koppeln(text);
  }

  final links = AppLinks();
  links.getInitialLink().then((u) {
    if (u != null) oeffnen(u);
  }, onError: (Object _) {});
  links.uriLinkStream.listen(oeffnen, onError: (Object _) {});
}
