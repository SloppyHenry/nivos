import 'package:flutter/widgets.dart';

import '../apps/gesicht.dart';
import '../kern/nivos.dart';
import '../kern/zustand.dart';
import 'texte.dart';

/// Hands the phone's state to every screen.
class Umgebung extends InheritedWidget {
  const Umgebung({
    super.key,
    required this.nivos,
    required this.mimik,
    required super.child,
  });
  final Nivos nivos;
  final MimikQuelle mimik;

  static Umgebung von(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Umgebung>()!;

  @override
  bool updateShouldNotify(Umgebung alt) => true;
}

extension NivosKontext on BuildContext {
  Nivos get nivos => Umgebung.von(this).nivos;
  Zustand get zustand => nivos.zustand;

  /// [text] in the phone's language.
  String t(String text) =>
      uebersetzen('${zustand.handy['sprache'] ?? 'de'}', text);

  /// A time of day (minutes after midnight) in the phone's format.
  String uhrzeit(int minute) {
    final h = minute ~/ 60 % 24;
    final m = (minute % 60).toString().padLeft(2, '0');
    if (zustand.handy['zeitformat'] != '12h') {
      return '${h.toString().padLeft(2, '0')}:$m';
    }
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:$m ${h < 12 ? 'AM' : 'PM'}';
  }

  /// Formats [betrag] as currency matching the game: "1.250 Gelt" (DE) or "1,250 CR" (EN).
  String geld(num betrag) =>
      geldText('${zustand.handy['sprache'] ?? 'de'}', betrag);

  /// Formats a decimal price such as a charging tariff ("0,60 Gelt" / "0.60 CR").
  String geldDezimal(double betrag) {
    final sprache = '${zustand.handy['sprache'] ?? 'de'}';
    final text = betrag.toStringAsFixed(2);
    if (sprache == 'en') return '$text CR';
    return '${text.replaceAll('.', ',')} Gelt';
  }

  /// A distance in the phone's units.
  String strecke(double meter) {
    if (zustand.handy['einheiten'] == 'imperial') {
      return '${(meter / 1609.344).toStringAsFixed(1)} mi';
    }
    return '${(meter / 1000).toStringAsFixed(1)} km';
  }
}

/// Language-aware currency formatter matching `UiFormat.money()` in the game.
String geldText(String sprache, num betrag) {
  final n = betrag.round();
  final negativ = n < 0;
  var ziffern = '${n.abs()}';
  final trenn = sprache == 'en' ? ',' : '.';
  var out = '';
  while (ziffern.length > 3) {
    out = '$trenn${ziffern.substring(ziffern.length - 3)}$out';
    ziffern = ziffern.substring(0, ziffern.length - 3);
  }
  final zahl = '${negativ ? '-' : ''}$ziffern$out';
  return sprache == 'en' ? '$zahl CR' : '$zahl Gelt';
}
