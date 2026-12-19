import 'package:flutter/material.dart';

import 'anordnung.dart';
import 'thema.dart';
import 'umgebung.dart';

/// Colour and app opened on tap, per widget kind.
const widgetFarbe = <String, Color>{
  'w.uhr': Neon.cyan,
  'w.geld': Neon.gruen,
  'w.schicht': Neon.gelb,
  'w.ruf': Neon.violett,
  'w.post': Neon.pink,
};
const widgetZiel = <String, String>{
  'w.uhr': 'status',
  'w.geld': 'status',
  'w.schicht': 'jobs',
  'w.ruf': 'status',
  'w.post': 'nachrichten',
};

/// A home screen widget: a glass panel with live values from the server state.
class StartWidget extends StatelessWidget {
  const StartWidget(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final c = widgetFarbe[id] ?? Neon.violett;
    return Container(
      decoration: glas(context, c, staerke: 0.5),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: switch (id) {
        'w.uhr' => _uhr(context),
        'w.geld' => _zwei(context, 'Geld', [
          (context.geld(context.zustand.bar), context.t('bar')),
          (context.geld(context.zustand.konto), context.t('Konto_Geld')),
        ]),
        'w.ruf' => _zwei(context, 'Ruf', [
          ('${context.zustand.ansehen}', context.t('Ansehen')),
          ('${context.zustand.strassenruf}', context.t('Straßenruf')),
        ]),
        'w.schicht' => _schicht(context),
        'w.post' => _post(context),
        _ => const SizedBox(),
      },
    );
  }

  Color get _farbe => widgetFarbe[id] ?? Neon.violett;

  Widget _kopf(BuildContext context, String text) => Text(
    context.t(text).toUpperCase(),
    maxLines: 1,
    overflow: TextOverflow.clip,
    style: pixelStil(_farbe, groesse: 10),
  );

  TextStyle _wert(BuildContext context, double groesse) => TextStyle(
    fontFamily: Schrift.mono,
    fontSize: groesse,
    color: Theme.of(context).colorScheme.onSurface,
    shadows: textLeuchten(_farbe, 0.4),
  );

  Widget _uhr(BuildContext context) {
    final n = context.nivos;
    final jetzt = n.jetzt();
    return Row(
      children: [
        Expanded(
          child: FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              context.uhrzeit(jetzt.hour * 60 + jetzt.minute),
              style: TextStyle(
                fontFamily: Schrift.mono,
                fontWeight: FontWeight.w500,
                fontSize: 38,
                color: Theme.of(context).colorScheme.onSurface,
                shadows: textLeuchten(_farbe, 0.45),
              ),
            ),
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _kopf(context, 'Spielzeit'),
            Text(
              context.uhrzeit(n.zustand.spielMinute(jetzt)),
              style: _wert(context, 20),
            ),
          ],
        ),
      ],
    );
  }

  Widget _zwei(BuildContext context, String titel, List<(String, String)> w) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _kopf(context, titel),
          const SizedBox(height: 4),
          for (final (wert, was) in w)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: wert, style: _wert(context, 14)),
                  TextSpan(
                    text: ' $was',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      );

  Widget _schicht(BuildContext context) {
    final s = context.zustand.schicht(context.nivos.jetzt());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _kopf(context, 'Schicht'),
        const SizedBox(height: 4),
        if (s == null)
          Text(context.t('Keine'), style: _wert(context, 14))
        else ...[
          Text(
            s.$1,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          Text(
            '${s.$2 ~/ 60}:${(s.$2 % 60).toString().padLeft(2, '0')}',
            style: _wert(context, 16),
          ),
        ],
      ],
    );
  }

  Widget _post(BuildContext context) {
    final z = context.zustand;
    final letzte = z.nachrichten.isEmpty ? null : z.nachrichten.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _kopf(context, 'Nachrichten'),
        const SizedBox(height: 4),
        Text(
          letzte == null
              ? context.t('Noch keine Nachrichten')
              : '${z.namen['${letzte['mit']}'] ?? letzte['mit']}: ${letzte['text']}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

/// Name of a widget kind in the phone's language.
String widgetName(BuildContext context, String id) =>
    context.t(widgetArten[id]?.$1 ?? id);
