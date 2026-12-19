import 'dart:async';

import 'package:flutter/material.dart';

import '../kern/nivos.dart' show Meldung;
import 'register.dart';
import 'start.dart';
import 'symbole.dart';
import 'thema.dart';
import 'umgebung.dart';

/// Lock screen, home screen, status bar, notification centre and the open app.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  bool? _gesperrt;
  String? _app;
  bool _zentrale = false;
  Timer? _takt;
  Timer? _bannerWeg;
  Object? _banner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Clocks and countdowns.
    _takt = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && context.nivos.sperrbildschirm) {
      setState(() => _gesperrt = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _takt?.cancel();
    _bannerWeg?.cancel();
    super.dispose();
  }

  void _oeffnen(String? app) => setState(() {
    _app = app;
    _zentrale = false;
  });

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final handy = n.zustand.handy;
    final gesperrt = _gesperrt ??= n.sperrbildschirm;
    if (n.banner != null && n.banner != _banner) {
      _banner = n.banner;
      _bannerWeg?.cancel();
      _bannerWeg = Timer(const Duration(seconds: 4), n.bannerWeg);
    }
    final wunsch = n.appWunsch;
    if (wunsch != null) {
      n.appWunsch = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _oeffnen(wunsch);
      });
    }
    final akzent = farbe(handy['akzent']);
    final app = apps[_app];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _oeffnen(null),
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: Hintergrund(
                id: '${handy['hintergrund'] ?? 'standard'}',
                akzent: akzent,
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  _Statusleiste(
                    antippen: gesperrt
                        ? null
                        : () => setState(() => _zentrale = !_zentrale),
                  ),
                  if (!n.online)
                    Container(
                      key: const Key('offline'),
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      padding: const EdgeInsets.all(6),
                      decoration: glas(context, Neon.pink, radius: 10),
                      child: Text(
                        '${context.t('Neu verbinden …')} ${n.meldung}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  Expanded(
                    child: gesperrt
                        ? _Sperre(
                            entsperren: () => setState(() => _gesperrt = false),
                          )
                        : _zentrale
                        ? _Zentrale(
                            sperren: () => setState(() {
                              _gesperrt = true;
                              _zentrale = false;
                            }),
                            oeffnen: _oeffnen,
                          )
                        : app != null && n.zustand.installiert.contains(_app)
                        ? Column(
                            children: [
                              _Kopf(
                                id: _app!,
                                titel: context.t(app.name),
                                zurueck: () => _oeffnen(null),
                              ),
                              Expanded(
                                child: Material(
                                  color: Theme.of(context).colorScheme.surface
                                      .withValues(alpha: 0.9),
                                  child: app.bauen(),
                                ),
                              ),
                            ],
                          )
                        : Startbildschirm(oeffnen: _oeffnen),
                  ),
                ],
              ),
            ),
            if (n.banner != null && !gesperrt)
              Positioned(
                left: 12,
                right: 12,
                top: 44,
                child: SafeArea(
                  child: _Meldung(
                    key: const Key('banner'),
                    meldung: n.banner!,
                    tippen: () {
                      final ziel = n.banner!.app;
                      n.bannerWeg();
                      _oeffnen(ziel);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Statusleiste extends StatelessWidget {
  const _Statusleiste({this.antippen});
  final VoidCallback? antippen;

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final jetzt = n.jetzt();
    final c = Theme.of(context).colorScheme;
    final stil = pixelStil(c.onSurface, groesse: 11, glow: false);
    final symbol = IconThemeData(
      size: 15,
      color: c.onSurface,
      shadows: textLeuchten(c.primary, 0.6),
    );
    return GestureDetector(
      key: const Key('statusleiste'),
      behavior: HitTestBehavior.opaque,
      onTap: antippen,
      child: IconTheme(
        data: symbol,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          child: Row(
            children: [
              Text(
                context.uhrzeit(jetzt.hour * 60 + jetzt.minute),
                style: stil.copyWith(shadows: textLeuchten(c.primary, 0.5)),
              ),
              const Spacer(),
              if (n.ruhezeit()) const Icon(Icons.bedtime),
              if (n.meldungen.isNotEmpty) const Icon(Icons.notifications),
              const SizedBox(width: 6),
              Text((n.sitzung?.serverName ?? '').toUpperCase(), style: stil),
              const SizedBox(width: 6),
              Icon(
                n.online
                    ? Icons.signal_cellular_alt
                    : Icons.signal_cellular_off,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Title bar of an open app: back to the home screen, the app's glyph and name.
class _Kopf extends StatelessWidget {
  const _Kopf({required this.id, required this.titel, required this.zurueck});
  final String id;
  final String titel;
  final VoidCallback zurueck;

  @override
  Widget build(BuildContext context) {
    final c = apps[id]?.farbton ?? Theme.of(context).colorScheme.primary;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
        border: Border(bottom: BorderSide(color: c, width: 1.5)),
        boxShadow: [
          BoxShadow(color: c.withValues(alpha: 0.45), blurRadius: 10),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(4, 2, 12, 2),
      child: Row(
        children: [
          IconButton(
            key: const Key('zurueck'),
            onPressed: zurueck,
            icon: Icon(Icons.chevron_left, color: c, shadows: textLeuchten(c)),
          ),
          PixelSymbol(id, farbe: c, groesse: 20, ersatz: apps[id]?.symbol),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              titel.toUpperCase(),
              overflow: TextOverflow.ellipsis,
              style: pixelStil(c, groesse: 16),
            ),
          ),
        ],
      ),
    );
  }
}

/// A notification as a glowing glass card.
class _Meldung extends StatelessWidget {
  const _Meldung({super.key, required this.meldung, this.tippen, this.zeit});
  final Meldung meldung;
  final VoidCallback? tippen;
  final String? zeit;

  @override
  Widget build(BuildContext context) {
    final app = apps[meldung.app];
    final c = app?.farbton ?? Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: tippen,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(10),
        decoration: glas(context, c, staerke: 0.45),
        child: Row(
          children: [
            Kachel(id: meldung.app, farbe: c, groesse: 36, ersatz: app?.symbol),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    meldung.titel,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  Text(
                    meldung.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (zeit != null)
              Text(zeit!, style: pixelStil(c, groesse: 9, glow: false)),
          ],
        ),
      ),
    );
  }
}

class _Sperre extends StatelessWidget {
  const _Sperre({required this.entsperren});
  final VoidCallback entsperren;

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final jetzt = n.jetzt();
    final c = Theme.of(context).colorScheme;
    return GestureDetector(
      key: const Key('sperre'),
      behavior: HitTestBehavior.opaque,
      onTap: entsperren,
      onVerticalDragEnd: (_) => entsperren(),
      child: Column(
        children: [
          const SizedBox(height: 48),
          Text(
            context.uhrzeit(jetzt.hour * 60 + jetzt.minute),
            style: Theme.of(context).textTheme.displayLarge,
          ),
          const SizedBox(height: 6),
          Text(
            '${context.t('Spielzeit').toUpperCase()} '
            '${context.uhrzeit(n.zustand.spielMinute(jetzt))}',
            key: const Key('spielzeit'),
            style: pixelStil(Neon.cyan, groesse: 13),
          ),
          const SizedBox(height: 28),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final m in n.meldungen.take(4)) _Meldung(meldung: m),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Icon(
                  Icons.keyboard_arrow_up,
                  color: c.primary,
                  shadows: textLeuchten(c.primary),
                ),
                Text(
                  context.t('Zum Entsperren tippen').toUpperCase(),
                  style: pixelStil(c.onSurface, groesse: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Quick settings and the notification list.
class _Zentrale extends StatelessWidget {
  const _Zentrale({required this.sperren, required this.oeffnen});
  final VoidCallback sperren;
  final void Function(String?) oeffnen;

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final h = n.zustand.handy;
    final ruhe =
        h['ruhezeiten'] is Map && (h['ruhezeiten'] as Map)['an'] == true;
    return Container(
      key: const Key('zentrale'),
      color: Neon.nacht.withValues(alpha: 0.55),
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              _Schalter(
                titel: 'Dunkel',
                symbol: Icons.dark_mode,
                farbe: Neon.violett,
                an: h['modus'] != 'hell',
                tippen: () => n.einstellen(
                  'modus',
                  h['modus'] != 'hell' ? 'hell' : 'dunkel',
                ),
              ),
              _Schalter(
                key: const Key('schnell_ruhe'),
                titel: 'Ruhezeiten',
                symbol: Icons.bedtime,
                farbe: Neon.cyan,
                an: ruhe,
                tippen: () => n.einstellen('ruhezeiten', {'an': !ruhe}),
              ),
              _Schalter(
                titel: 'Einstellungen',
                symbol: Icons.tune,
                farbe: Neon.gelb,
                an: false,
                tippen: () => oeffnen('einstellungen'),
              ),
              _Schalter(
                key: const Key('schnell_sperren'),
                titel: 'Sperren',
                symbol: Icons.lock,
                farbe: Neon.pink,
                an: false,
                tippen: sperren,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.t('Benachrichtigungen').toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: pixelStil(Theme.of(context).colorScheme.primary),
                ),
              ),
              if (n.meldungen.isNotEmpty)
                TextButton(
                  onPressed: n.meldungenLeeren,
                  child: Text(context.t('Alle löschen')),
                ),
            ],
          ),
          if (n.meldungen.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(context.t('Keine Benachrichtigungen')),
            ),
          for (final m in n.meldungen)
            _Meldung(
              meldung: m,
              zeit: context.uhrzeit(m.zeit.hour * 60 + m.zeit.minute),
              tippen: () => oeffnen(m.app),
            ),
        ],
      ),
    );
  }
}

/// A square quick-settings tile that glows while switched on.
class _Schalter extends StatelessWidget {
  const _Schalter({
    super.key,
    required this.titel,
    required this.symbol,
    required this.farbe,
    required this.an,
    required this.tippen,
  });
  final String titel;
  final IconData symbol;
  final Color farbe;
  final bool an;
  final VoidCallback tippen;

  @override
  Widget build(BuildContext context) => Expanded(
    child: GestureDetector(
      onTap: tippen,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 62,
            height: 62,
            decoration: ShapeDecoration(
              color: an
                  ? farbe.withValues(alpha: 0.3)
                  : Neon.nacht.withValues(alpha: 0.8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(17),
                side: BorderSide(
                  color: farbe.withValues(alpha: an ? 1 : 0.55),
                  width: 1.5,
                ),
              ),
              shadows: leuchten(farbe, an ? 1.1 : 0.25),
            ),
            child: Icon(
              symbol,
              color: an ? Colors.white : farbe,
              shadows: textLeuchten(farbe, an ? 1 : 0.5),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.t(titel),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: pixelStil(
              Theme.of(context).colorScheme.onSurface,
              groesse: 8,
              glow: false,
            ),
          ),
        ],
      ),
    ),
  );
}
