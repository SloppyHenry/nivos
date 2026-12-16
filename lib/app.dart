import 'package:flutter/material.dart';

import 'apps/gesicht.dart';
import 'kern/nivos.dart';
import 'login_ansicht.dart';
import 'os/shell.dart';
import 'os/thema.dart';
import 'os/umgebung.dart';

class NivosApp extends StatefulWidget {
  const NivosApp({super.key, required this.nivos, required this.mimik});
  final Nivos nivos;
  final MimikQuelle mimik;

  @override
  State<NivosApp> createState() => _NivosAppState();
}

class _NivosAppState extends State<NivosApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.nivos.starten();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `inactive` is a passing overlay or a desktop window without focus: still visible.
    if (state == AppLifecycleState.inactive) return;
    widget.nivos.sichtbar(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.nivos,
      builder: (context, _) {
        final n = widget.nivos;
        final handy = n.zustand.handy;
        final akzent = farbe(handy['akzent']);
        final schrift = switch (handy['schrift']) {
          'klein' => 0.85,
          'gross' => 1.25,
          _ => 1.0,
        };
        return MaterialApp(
          title: 'NivOS',
          debugShowCheckedModeBanner: false,
          theme: thema(akzent, Brightness.light),
          darkTheme: thema(akzent, Brightness.dark),
          themeMode: switch (handy['modus']) {
            'hell' => ThemeMode.light,
            'system' => ThemeMode.system,
            _ => ThemeMode.dark,
          },
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(schrift)),
            child: Umgebung(nivos: n, mimik: widget.mimik, child: child!),
          ),
          home: n.eingerichtet
              ? const Shell()
              : LoginAnsicht(
                  verbinden: n.anmelden,
                  koppeln: n.koppeln,
                  wartet: n.wartet,
                  meldung: n.meldung,
                ),
        );
      },
    );
  }
}
