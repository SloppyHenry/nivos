import 'package:flutter/material.dart';

import '../apps/auftraege.dart';
import '../apps/einstellungen.dart';
import '../apps/extras.dart';
import '../apps/jobs.dart';
import '../apps/kamera.dart';
import '../apps/kontakte.dart';
import '../apps/nachrichten.dart';
import '../apps/status.dart';
import '../apps/store.dart';
import 'thema.dart';

/// An app of the phone. Which ones are installed is decided by the server.
class AppEintrag {
  const AppEintrag(this.name, this.symbol, this.farbton, this.bauen);
  final String name;
  final IconData symbol;
  final Color farbton;
  final Widget Function() bauen;
}

final Map<String, AppEintrag> apps = {
  'einstellungen': AppEintrag(
    'Einstellungen',
    Icons.tune,
    Neon.violett,
    () => const EinstellungenApp(),
  ),
  'status': AppEintrag(
    'Status',
    Icons.speed,
    Neon.cyan,
    () => const StatusApp(),
  ),
  'kontakte': AppEintrag(
    'Kontakte',
    Icons.people_alt,
    Neon.gelb,
    () => const KontakteApp(),
  ),
  'nachrichten': AppEintrag(
    'Nachrichten',
    Icons.forum,
    Neon.pink,
    () => const NachrichtenApp(),
  ),
  'store': AppEintrag(
    'Store',
    Icons.widgets,
    Neon.gruen,
    () => const StoreApp(),
  ),
  'kamera': AppEintrag(
    'Kamera',
    Icons.face_retouching_natural,
    Neon.pink,
    () => const KameraApp(),
  ),
  'jobs': AppEintrag('Jobs', Icons.work, Neon.gelb, () => const JobsApp()),
  'auftraege': AppEintrag(
    'Aufträge',
    Icons.assignment,
    Neon.gruen,
    () => const AuftraegeApp(),
  ),
  'rechner': AppEintrag(
    'Rechner',
    Icons.calculate,
    Neon.cyan,
    () => const RechnerApp(),
  ),
  'wuerfel': AppEintrag(
    'Würfel',
    Icons.casino,
    Neon.violett,
    () => const WuerfelApp(),
  ),
  'neonlicht': AppEintrag(
    'Neonlicht',
    Icons.highlight,
    Neon.gruen,
    () => const NeonlichtApp(),
  ),
};
