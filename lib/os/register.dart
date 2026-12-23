import 'package:flutter/material.dart';

import '../apps/auftraege.dart';
import '../apps/eauto.dart';
import '../apps/einstellungen.dart';
import '../apps/extras.dart';
import '../apps/haustier.dart';
import '../apps/jobs.dart';
import '../apps/kamera.dart';
import '../apps/kino.dart';
import '../apps/kontakte.dart';
import '../apps/laden.dart';
import '../apps/musik.dart';
import '../apps/nachrichten.dart';
import '../apps/inventar.dart';
import '../apps/navi.dart';
import '../apps/immobilien.dart';
import '../apps/taxi.dart';
import '../apps/einrichten.dart';
import '../apps/shop.dart';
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
  'musik': AppEintrag(
    'Musik',
    Icons.headphones,
    Neon.fensterWarm,
    () => const MusikApp(),
  ),
  'kino': AppEintrag(
    'Kino',
    Icons.movie,
    Neon.pink,
    () => const KinoApp(),
  ),
  'jobs': AppEintrag('Jobs', Icons.work, Neon.gelb, () => const JobsApp()),
  'auftraege': AppEintrag(
    'Aufträge',
    Icons.assignment,
    Neon.gruen,
    () => const AuftraegeApp(),
  ),
  'eauto': AppEintrag(
    'E-Auto',
    Icons.electric_car,
    Neon.cyan,
    () => const EAutoApp(),
  ),
  'laden': AppEintrag(
    'Laden',
    Icons.ev_station,
    Neon.gruen,
    () => const LadenApp(),
  ),
  'navi': AppEintrag(
    'Navi',
    Icons.navigation,
    Neon.pink,
    () => const NaviApp(),
  ),
  'taxi': AppEintrag(
    'Taxi',
    Icons.local_taxi,
    Neon.gelb,
    () => const TaxiApp(),
  ),
  'inventar': AppEintrag(
    'Inventar',
    Icons.backpack,
    Neon.cyan,
    () => const InventarApp(),
  ),
  'wohnung': AppEintrag(
    'Einrichten',
    Icons.weekend,
    Neon.pink,
    () => const EinrichtenApp(),
  ),
  'shop': AppEintrag(
    'Nivo Shop',
    Icons.shopping_bag,
    Neon.gelb,
    () => const ShopApp(),
  ),
  'immobilien': AppEintrag(
    'Immobilien',
    Icons.apartment,
    Neon.cyan,
    () => const ImmobilienApp(),
  ),
  'haustier': AppEintrag(
    'Haustiere',
    Icons.pets,
    Neon.gelb,
    () => const HaustierApp(),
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
