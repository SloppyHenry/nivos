import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';

import 'anordnung.dart';
import 'register.dart';
import 'startwidgets.dart';
import 'symbole.dart';
import 'thema.dart';
import 'umgebung.dart';

const _zeile = 100.0;
const _rand = 10.0;

/// The home screen. Long press an icon or widget to move it; in edit mode icons wiggle,
/// widgets can be removed and added. The layout is saved in `handy.anordnung`.
class Startbildschirm extends StatefulWidget {
  const Startbildschirm({super.key, required this.oeffnen});
  final void Function(String?) oeffnen;

  @override
  State<Startbildschirm> createState() => _StartState();
}

class _StartState extends State<Startbildschirm>
    with SingleTickerProviderStateMixin {
  /// Layout changed here and not yet confirmed by the server.
  Anordnung? _lokal;
  Object? _handyBeimSenden;
  bool _bearbeiten = false;
  String? _zieht;
  late final _wackeln = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void dispose() {
    _wackeln.dispose();
    super.dispose();
  }

  List<String> get _gespeichert => [
    for (final a in (context.zustand.handy['anordnung'] as List?) ?? const [])
      '$a',
  ];

  Anordnung _aktuell() {
    final z = context.zustand;
    if (_lokal != null &&
        _zieht == null &&
        _handyBeimSenden != null &&
        !identical(z.handy, _handyBeimSenden)) {
      _lokal = null;
    }
    return _lokal ??
        Anordnung.aus(
          _gespeichert,
          z.installiert.where(apps.containsKey).toList(),
        );
  }

  void _bearbeitung(bool an) {
    setState(() => _bearbeiten = an);
    if (an) {
      _wackeln.repeat(reverse: true);
    } else {
      _wackeln.stop();
      _wackeln.value = 0;
    }
  }

  void _aendern(void Function(Anordnung a) was) =>
      setState(() => was(_lokal ??= _aktuell().kopie()));

  void _speichern() {
    final a = _lokal;
    if (a == null) return;
    final neu = a.kodieren();
    if (listEquals(neu, _gespeichert)) {
      setState(() => _lokal = null);
      return;
    }
    _handyBeimSenden = context.zustand.handy;
    context.nivos.einstellen('anordnung', neu);
  }

  Future<void> _widgetWaehlen(Anordnung a) async {
    final frei = widgetArten.keys.where((w) => !a.start.contains(w)).toList();
    final wahl = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(12),
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                context.t('Widget hinzufügen').toUpperCase(),
                style: pixelStil(Theme.of(c).colorScheme.primary),
              ),
            ),
            if (frei.isEmpty)
              ListTile(title: Text(context.t('Alle Widgets sind schon da'))),
            for (final w in frei)
              ListTile(
                key: Key('neu_$w'),
                leading: Icon(
                  Icons.widgets_outlined,
                  color: widgetFarbe[w],
                  shadows: textLeuchten(widgetFarbe[w]!),
                ),
                title: Text(widgetName(context, w)),
                onTap: () => Navigator.pop(c, w),
              ),
          ],
        ),
      ),
    );
    if (wahl == null || !mounted) return;
    _aendern((a) => a.hinzufuegen(wahl));
    _speichern();
  }

  @override
  Widget build(BuildContext context) {
    final a = _aktuell();
    final akzent = Theme.of(context).colorScheme.primary;
    return Column(
      key: const Key('start'),
      children: [
        if (_bearbeiten)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Row(
              children: [
                OutlinedButton.icon(
                  key: const Key('widget_neu'),
                  onPressed: () => _widgetWaehlen(a),
                  icon: const Icon(Icons.add),
                  label: Text(context.t('Widget')),
                ),
                const Spacer(),
                FilledButton(
                  key: const Key('fertig'),
                  onPressed: () => _bearbeitung(false),
                  child: Text(context.t('Fertig')),
                ),
              ],
            ),
          ),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _bearbeiten ? () => _bearbeitung(false) : null,
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                physics: _zieht == null
                    ? null
                    : const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.all(_rand),
                child: _raster(a, box.maxWidth - 2 * _rand),
              ),
            ),
          ),
        ),
        _dock(a, akzent),
      ],
    );
  }

  Widget _raster(Anordnung a, double weite) {
    final spalte = weite / 4;
    final plaetze = a.plaetze();
    final zeilen = plaetze.fold(0, (m, p) => math.max(m, p.$2 + 1));
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) {
        if (a.start.isEmpty || a.start.last != d.data) {
          _aendern((a) => a.ansEnde(d.data, insDock: false));
        }
        return true;
      },
      builder: (context, _, _) => SizedBox(
        height: math.max(zeilen + 1, 5) * _zeile,
        child: Stack(
          children: [
            for (final (i, id) in a.start.indexed)
              AnimatedPositioned(
                key: ValueKey(id),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: plaetze[i].$1 * spalte,
                top: plaetze[i].$2 * _zeile,
                width: breite(id) * spalte,
                height: _zeile,
                child: _eintrag(id, Size(breite(id) * spalte, _zeile)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _dock(Anordnung a, Color akzent) => DragTarget<String>(
    onWillAcceptWithDetails: (d) {
      if (!istWidget(d.data) &&
          !a.dock.contains(d.data) &&
          a.dock.length < dockPlaetze) {
        _aendern((a) => a.ansEnde(d.data, insDock: true));
      }
      return !istWidget(d.data);
    },
    builder: (context, kommt, _) => Container(
      key: const Key('dock'),
      height: 88,
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      decoration: glas(
        context,
        akzent,
        radius: 26,
        staerke: kommt.isEmpty ? 0.6 : 1.2,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final id in a.dock)
            SizedBox(
              width: 72,
              child: _eintrag(id, const Size(72, 88), imDock: true),
            ),
        ],
      ),
    ),
  );

  /// One icon or widget: tap opens, long press drags, hovering another moves there.
  Widget _eintrag(String id, Size groesse, {bool imDock = false}) {
    final inhalt = _inhalt(id, imDock);
    // One widget type in both modes, so a drag survives entering edit mode.
    final ziehbar = LongPressDraggable<String>(
      data: id,
      delay: _bearbeiten ? const Duration(milliseconds: 60) : kLongPressTimeout,
      feedback: _schwebend(id, groesse, imDock),
      childWhenDragging: Opacity(opacity: 0.25, child: inhalt),
      onDragStarted: () => _angefasst(id),
      onDragEnd: (_) => _losgelassen(),
      child: inhalt,
    );
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) {
        if (d.data != id) _aendern((a) => a.schieben(d.data, id));
        return true;
      },
      builder: (context, _, _) => GestureDetector(
        key: Key(istWidget(id) ? 'widget_$id' : 'app_$id'),
        onTap: _bearbeiten
            ? null
            : () => widget.oeffnen(istWidget(id) ? widgetZiel[id] : id),
        child: _wackelnd(id, ziehbar),
      ),
    );
  }

  void _angefasst(String id) {
    if (!_bearbeiten) _bearbeitung(true);
    setState(() {
      _zieht = id;
      _lokal ??= _aktuell().kopie();
    });
  }

  void _losgelassen() {
    setState(() => _zieht = null);
    _speichern();
  }

  Widget _wackelnd(String id, Widget kind) {
    final phase = id.hashCode.isEven ? 1.0 : -1.0;
    final weite = istWidget(id) ? 0.012 : 0.035;
    return AnimatedBuilder(
      animation: _wackeln,
      builder: (context, kind) => Transform.rotate(
        angle: _bearbeiten ? weite * phase * (_wackeln.value - 0.5) : 0,
        child: kind,
      ),
      child: kind,
    );
  }

  Widget _schwebend(String id, Size groesse, bool imDock) => Transform.scale(
    scale: 1.08,
    child: SizedBox.fromSize(
      size: groesse,
      child: Material(
        type: MaterialType.transparency,
        child: _inhalt(id, imDock, hell: 1.8),
      ),
    ),
  );

  Widget _inhalt(String id, bool imDock, {double hell = 1}) {
    if (istWidget(id)) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: StartWidget(id),
            ),
          ),
          if (_bearbeiten)
            Positioned(
              left: -2,
              top: -2,
              child: _Weg(
                key: Key('weg_$id'),
                tippen: () {
                  _aendern((a) => a.entfernen(id));
                  _speichern();
                },
              ),
            ),
        ],
      );
    }
    return _AppSymbol(id, klein: imDock, hell: hell);
  }
}

class _Weg extends StatelessWidget {
  const _Weg({super.key, required this.tippen});
  final VoidCallback tippen;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: tippen,
    child: Container(
      width: 24,
      height: 24,
      decoration: ShapeDecoration(
        color: Neon.nacht,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7),
          side: const BorderSide(color: Neon.pink, width: 1.5),
        ),
        shadows: leuchten(Neon.pink),
      ),
      child: const Icon(Icons.remove, size: 16, color: Neon.pink),
    ),
  );
}

class _AppSymbol extends StatelessWidget {
  const _AppSymbol(this.id, {this.klein = false, this.hell = 1});
  final String id;
  final bool klein;
  final double hell;

  @override
  Widget build(BuildContext context) {
    final app = apps[id]!;
    final z = context.zustand;
    var neu = 0;
    if (id == 'nachrichten') {
      for (final mit in {for (final m in z.nachrichten) '${m['mit']}'}) {
        neu += z.ungelesen(mit);
      }
    }
    final symbol = Kachel(
      id: id,
      farbe: app.farbton,
      groesse: klein ? 54 : 58,
      ersatz: app.symbol,
      hell: hell,
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Badge(
          isLabelVisible: neu > 0,
          backgroundColor: Neon.pink,
          textColor: Neon.nacht,
          label: Text('$neu'),
          child: symbol,
        ),
        if (!klein)
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Text(
              context.t(app.name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: pixelStil(
                Theme.of(context).colorScheme.onSurface,
                groesse: 9,
              ).copyWith(shadows: textLeuchten(app.farbton, 0.5)),
            ),
          ),
      ],
    );
  }
}
