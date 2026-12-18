import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';
import 'eauto.dart';
import 'karte3d.dart';
import 'laeden.dart';
import 'navi_schritte.dart';

/// Navigation on a 3D city map: buildings, roads, you, your car, the charging stations and the
/// route. Drag to move, pinch to zoom, turn with two fingers, swipe two fingers up or down to
/// tilt. Tap the map or a shortcut to set a goal; the server computes the route and shows it in
/// the game too.
class NaviApp extends StatefulWidget {
  const NaviApp({super.key});

  @override
  State<NaviApp> createState() => _NaviState();
}

class _NaviState extends State<NaviApp> {
  Timer? _ort;
  final _kamera = Kamera();
  int _version = 0;
  bool _ausgerichtet = false;
  Object? _planVon;
  int? _angefragt;
  Object? _angefragtFuer;
  KartenDaten? _daten;
  double _skalaVor = 1;
  double _drehungVor = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final n = context.nivos;
      if (n.zustand.plan.isEmpty) n.anfragen('stadtplan_holen');
      n.anfragen('ort_holen');
      // Shops for the map and the list; older servers without shops refuse quietly.
      n.leiseAnfragen('laeden_holen');
    });
    _ort = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) context.nivos.anfragen('ort_holen');
    });
  }

  @override
  void dispose() {
    _ort?.cancel();
    super.dispose();
  }

  void _ziel(Map<String, dynamic> wo, String name) => context.nivos.anfragen(
    'navi_ziel',
    {'x': wo['x'], 'z': wo['z'], 'name': name},
  );

  void _laeden() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(c).size.height * 0.75,
      ),
      child: SafeArea(
        child: LaedenAnsicht(
          ziel: (l) {
            _ziel(l, '${l['name']}');
            Navigator.pop(c);
          },
        ),
      ),
    ),
  );

  void _bewegt(void Function() was) => setState(() {
    was();
    _version++;
  });

  static Offset? _ort2(Map<String, dynamic> m) => m['x'] is num && m['z'] is num
      ? Offset((m['x'] as num).toDouble(), (m['z'] as num).toDouble())
      : null;

  /// First look: at the player (or the car, or the middle of the map), the city in view.
  void _ausrichten(Zustand z) {
    final g = z.plan['grenzen'] as List? ?? const [0, 0, 0, 0];
    double v(int i) => (g.length > i ? g[i] as num : 0).toDouble();
    final mitte =
        _ort2(z.ort) ??
        (z.auto['abgestellt'] == true ? _ort2(z.auto) : null) ??
        Offset((v(0) + v(2)) / 2, (v(1) + v(3)) / 2);
    _kamera
      ..zielX = mitte.dx
      ..zielZ = mitte.dy
      ..abstand = min(
        max(v(2) - v(0), v(3) - v(1)) * 0.6,
        900,
      ).clamp(Kamera.minAbstand, Kamera.maxAbstand).toDouble();
    _ausgerichtet = true;
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    if (z.plan.isEmpty) {
      return Center(
        child: Text(context.t(z.fehler.isNotEmpty ? z.fehler : 'Lade Karte …')),
      );
    }
    if (!identical(_planVon, z.gebaeudeTeile) || _daten == null) {
      _planVon = z.gebaeudeTeile;
      _daten = KartenDaten(z.plan, z.gebaeudeTeile.values.expand((t) => t));
    }
    if (!identical(_angefragtFuer, z.plan)) {
      _angefragtFuer = z.plan;
      _angefragt = null;
    }
    final teil = z.naechsterGebaeudeTeil;
    if (teil != null && teil != _angefragt) {
      _angefragt = teil;
      // One part after the other; each answer brings the request for the next.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => n.anfragen('gebaeude_holen', {'teil': teil}),
      );
    }
    if (!_ausgerichtet) _ausrichten(z);
    final auto = z.auto;
    final naechste =
        ([...z.saeulen]
              ..sort((a, b) => abstandM(a, auto).compareTo(abstandM(b, auto))))
            .firstOrNull;
    final ziel = Zustand.karte(z.navi['ziel']);
    final route = [
      for (final q in z.navi['punkte'] as List? ?? const [])
        Offset((q[0] as num).toDouble(), (q[1] as num).toDouble()),
    ];
    final schritt = z.angekommen.isEmpty
        ? naechsterSchritt(z.navi, z.ort)
        : null;
    return Column(
      children: [
        if (z.fehler.isNotEmpty) ListTile(dense: true, title: Text(z.fehler)),
        ListTile(
          dense: true,
          leading: const Icon(Icons.navigation, color: Neon.pink),
          title: Text(
            z.angekommen.isNotEmpty
                ? '${context.t('Angekommen')}: ${z.angekommen['name'] ?? context.t('Ziel')}'
                : z.navi.isEmpty
                ? context.t('Tippe auf die Karte für ein Ziel')
                : '${ziel['name'] ?? context.t('Ziel')} · ${context.strecke(Zustand.zahl(z.navi['meter']).toDouble())}'
                      '${z.navi['sekunden'] is num ? ' · ${minuten(z.navi['sekunden'] as num)} min' : ''}',
            key: const Key('navi_ziel'),
          ),
          trailing: z.navi.isEmpty
              ? null
              : IconButton(
                  key: const Key('navi_loeschen'),
                  tooltip: context.t('Route löschen'),
                  icon: const Icon(Icons.close),
                  onPressed: () => n.anfragen('navi_ziel', {'loeschen': 1}),
                ),
        ),
        if (schritt != null) _schrittZeile(schritt),
        Expanded(
          child: ClipRect(
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  GestureDetector(
                    key: const Key('navi_karte'),
                    onTapUp: (d) {
                      final p = _kamera
                          .blick(box.biggest)
                          .boden(d.localPosition);
                      if (p != null) {
                        _ziel({'x': p.x, 'z': p.z}, context.t('Kartenpunkt'));
                      }
                    },
                    onScaleStart: (_) {
                      _skalaVor = 1;
                      _drehungVor = 0;
                    },
                    onScaleUpdate: (d) => _bewegt(() {
                      if (d.pointerCount >= 2) {
                        _kamera
                          ..zoomen(d.scale / _skalaVor)
                          ..drehen(d.rotation - _drehungVor)
                          ..neigen(-d.focalPointDelta.dy * 0.006);
                        _skalaVor = d.scale;
                        _drehungVor = d.rotation;
                      } else {
                        _kamera.schieben(
                          d.focalPointDelta.dx,
                          d.focalPointDelta.dy,
                          box.biggest.height,
                        );
                      }
                    }),
                    child: CustomPaint(
                      size: box.biggest,
                      painter: Karte3dMaler(
                        daten: _daten!,
                        kamera: _kamera,
                        route: route,
                        ich: _ort2(z.ort),
                        auto: auto['abgestellt'] == true ? _ort2(auto) : null,
                        autoYaw: (auto['yaw'] as num?)?.toDouble(),
                        laeden: [
                          for (final l in z.laedenAn ? z.ladenOrte : const [])
                            if (_ort2(l) case final o?)
                              (p: o, offen: l['offen'] == true),
                        ],
                        version: _version,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Column(
                      children: [
                        _knopf('navi_kompass', Icons.explore, 'Norden', () {
                          _kamera.drehung = 0;
                        }),
                        _knopf('navi_3d', Icons.view_in_ar, '2D / 3D', () {
                          _kamera.neigung = _kamera.neigung > 1.3
                              ? 0.75
                              : Kamera.maxNeigung;
                        }),
                        _knopf('navi_hier', Icons.my_location, 'Zu mir', () {
                          final o = _ort2(z.ort);
                          if (o != null) {
                            _kamera
                              ..zielX = o.dx
                              ..zielZ = o.dy;
                          }
                        }),
                        _knopf('navi_plus', Icons.add, '+', () {
                          _kamera.zoomen(1.5);
                        }),
                        _knopf('navi_minus', Icons.remove, '−', () {
                          _kamera.zoomen(1 / 1.5);
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            children: [
              if (auto['abgestellt'] == true)
                ActionChip(
                  key: const Key('navi_auto'),
                  avatar: const Icon(Icons.directions_car, size: 18),
                  label: Text(context.t('Mein Auto')),
                  onPressed: () => _ziel(auto, context.t('Mein Auto')),
                ),
              if (z.laedenAn && z.fehlerZu['laeden_holen'] == null)
                ActionChip(
                  key: const Key('navi_laeden'),
                  avatar: const Icon(Icons.storefront, size: 18),
                  label: Text(context.t('Läden')),
                  onPressed: _laeden,
                ),
              if (naechste != null)
                ActionChip(
                  key: const Key('navi_saeule'),
                  avatar: const Icon(Icons.ev_station, size: 18),
                  label: Text(context.t('Nächste Ladesäule')),
                  onPressed: () => _ziel(naechste, '${naechste['name']}'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// The next turn: icon, what to do and in how many metres; tap for the whole list.
  Widget _schrittZeile(Map<String, dynamic> s) {
    final (text, symbol) = schrittArten[s['art']] ?? ('Weiter', Icons.straight);
    final m = (s['in_m'] as num).toDouble();
    return ListTile(
      key: const Key('navi_schritt'),
      dense: true,
      leading: Icon(symbol, color: Neon.cyan, size: 32),
      title: Text(context.t(text)),
      subtitle: Text(
        m < 1000 ? '${(m / 10).round() * 10} m' : context.strecke(m),
      ),
      onTap: () => _alleSchritte(),
    );
  }

  void _alleSchritte() {
    final liste = context.nivos.zustand.navi['schritte'] as List? ?? const [];
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => ListView(
        key: const Key('navi_schritte'),
        children: [
          for (final s in liste.whereType<Map>())
            ListTile(
              dense: true,
              leading: Icon(
                (schrittArten[s['art']] ?? ('', Icons.straight)).$2,
              ),
              title: Text(
                context.t(
                  (schrittArten[s['art']] ?? ('Weiter', Icons.straight)).$1,
                ),
              ),
              trailing: Text(
                context.strecke((s['bei_m'] as num? ?? 0).toDouble()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _knopf(
    String key,
    IconData symbol,
    String hilfe,
    void Function() tun,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: IconButton.filledTonal(
      key: Key(key),
      tooltip: context.t(hilfe),
      icon: Icon(symbol),
      onPressed: () => _bewegt(tun),
    ),
  );
}
