import 'package:flutter/material.dart';

import 'app.dart';
import 'apps/gesicht_kamera.dart';
import 'kern/leitung.dart';
import 'kern/nivos.dart';
import 'kern/tresor.dart';
import 'src/rust/frb_generated.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  runApp(
    NivosApp(
      nivos: Nivos(RustLeitung(), SichererTresor()),
      mimik: KameraMimik(),
    ),
  );
}
