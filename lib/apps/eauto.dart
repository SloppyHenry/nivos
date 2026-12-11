import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Distance between two map points in m.
double abstandM(Map<String, dynamic> a, Map<String, dynamic> b) {
  double v(Map<String, dynamic> m, String k) => (m[k] as num? ?? 0).toDouble();
  return sqrt(pow(v(a, 'x') - v(b, 'x'), 2) + pow(v(a, 'z') - v(b, 'z'), 2));
}

/// Redraws every second while open (charging progress, clock-based estimates).
mixin Sekundentakt<T extends StatefulWidget> on State<T> {
  Timer? _takt;

  @override
  void initState() {
    super.initState();
    _takt = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) beimOeffnen();
    });
  }

  /// Requests to send when the app opens.
  void beimOeffnen() {}

  @override
  void dispose() {
    _takt?.cancel();
    super.dispose();
  }
}

/// The electric car: battery, range, where it stands and the running charge.
class EAutoApp extends StatefulWidget {
  const EAutoApp({super.key});

  @override
  State<EAutoApp> createState() => _EAutoState();
}

class _EAutoState extends State<EAutoApp> with Sekundentakt {
  @override
  void beimOeffnen() {
    final n = context.nivos;
    if (n.zustand.plan.isEmpty) n.anfragen('stadtplan_holen');
    n.anfragen('ort_holen');
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final auto = z.auto;
    if (auto.isEmpty) {
      return Center(child: Text(context.t('Du hast kein E-Auto')));
    }
    final voll = Zustand.zahl(auto['akku_max']);
    final wh = z.whJetzt(n.jetzt());
    final anteil = voll > 0 ? wh / voll : 0.0;
    final verbrauch = (z.tarif['verbrauch_wh_m'] as num?)?.toDouble() ?? 2.0;
    final reichweite = wh / verbrauch;
    final farbe = anteil < 0.15
        ? Neon.pink
        : anteil < 0.4
        ? Neon.gelb
        : Neon.gruen;
    final l = z.ladung;
    final saeule = z.saeulen.where((s) => s['id'] == l['saeule']).firstOrNull;
    final abgestellt = auto['abgestellt'] == true;
    final ort = z.ort;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (z.fehler.isNotEmpty) ListTile(title: Text(z.fehler)),
        _Akku(anteil: anteil, farbe: farbe, laedt: l.isNotEmpty),
        const SizedBox(height: 12),
        Center(
          child: Text(
            '${(anteil * 100).floor()} %',
            key: const Key('eauto_prozent'),
            style: TextStyle(
              fontFamily: Schrift.pixel,
              fontSize: 40,
              color: farbe,
              shadows: [Shadow(color: farbe, blurRadius: 12)],
            ),
          ),
        ),
        Center(
          child: Text(
            '${context.t('Reichweite')} ${context.strecke(reichweite)}',
            key: const Key('eauto_reichweite'),
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          leading: Icon(
            abgestellt ? Icons.local_parking : Icons.directions_car,
          ),
          title: Text(
            context.t(abgestellt ? 'Abgestellt' : 'Unterwegs'),
            key: const Key('eauto_ort'),
          ),
          subtitle: Text(
            ort.isEmpty || !abgestellt
                ? '${(auto['x'] as num? ?? 0).round()} / ${(auto['z'] as num? ?? 0).round()}'
                : '${context.strecke(abstandM(ort, auto))} ${context.t('von dir')}',
          ),
          trailing: abgestellt
              ? IconButton(
                  key: const Key('eauto_hin'),
                  tooltip: context.t('Hinführen'),
                  icon: const Icon(Icons.navigation),
                  onPressed: () => n.anfragen('navi_ziel', {
                    'x': auto['x'],
                    'z': auto['z'],
                    'name': context.t('Mein Auto'),
                  }),
                )
              : null,
        ),
        if (l.isNotEmpty) ...[
          ListTile(
            leading: const Icon(Icons.ev_station, color: Neon.cyan),
            title: Text(
              '${context.t('Lädt an')} ${saeule?['name'] ?? l['saeule']}',
            ),
            subtitle: Text(
              '${context.t('bis')} ${Zustand.zahl(l['wh_ziel']) * 100 ~/ max(voll, 1)} % · '
              '${context.t('bezahlt')} ${Zustand.zahl(l['bezahlt'])} CR',
            ),
          ),
          FilledButton.tonal(
            key: const Key('eauto_laden_stopp'),
            onPressed: () => n.anfragen('laden_beenden'),
            child: Text(context.t('Laden beenden')),
          ),
        ],
      ],
    );
  }
}

/// A battery in neon outline, filled by [anteil].
class _Akku extends StatelessWidget {
  const _Akku({required this.anteil, required this.farbe, required this.laedt});
  final double anteil;
  final Color farbe;
  final bool laedt;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 2.6,
      child: CustomPaint(painter: _AkkuMaler(anteil.clamp(0, 1), farbe, laedt)),
    );
  }
}

class _AkkuMaler extends CustomPainter {
  _AkkuMaler(this.anteil, this.farbe, this.laedt);
  final double anteil;
  final Color farbe;
  final bool laedt;

  @override
  void paint(Canvas canvas, Size size) {
    final pol = size.width * 0.05;
    final koerper = Rect.fromLTWH(0, 0, size.width - pol, size.height);
    final rahmen = Paint()
      ..color = farbe
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(koerper, const Radius.circular(10)),
      rahmen,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        size.width - pol,
        size.height * 0.3,
        pol * 0.8,
        size.height * 0.4,
      ),
      Paint()..color = farbe,
    );
    final innen = koerper.deflate(9);
    final fuellung = Rect.fromLTWH(
      innen.left,
      innen.top,
      innen.width * anteil,
      innen.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(fuellung, const Radius.circular(5)),
      Paint()..color = farbe.withValues(alpha: 0.75),
    );
    if (laedt) {
      final blitz = Path()
        ..moveTo(koerper.center.dx + 6, koerper.top + 12)
        ..lineTo(koerper.center.dx - 14, koerper.center.dy + 4)
        ..lineTo(koerper.center.dx, koerper.center.dy + 4)
        ..lineTo(koerper.center.dx - 6, koerper.bottom - 12)
        ..lineTo(koerper.center.dx + 14, koerper.center.dy - 4)
        ..lineTo(koerper.center.dx, koerper.center.dy - 4)
        ..close();
      canvas.drawPath(blitz, Paint()..color = Neon.nacht);
    }
  }

  @override
  bool shouldRepaint(_AkkuMaler alt) =>
      alt.anteil != anteil || alt.farbe != farbe || alt.laedt != laedt;
}
