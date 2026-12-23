import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Home value of the chosen home as the game computed it (`stand.wohnwert`): the number and
/// its name, the parts as bars, what is missing, the tips and the furnishing goals. Folded
/// up it is one line.
class WohnwertKarte extends StatelessWidget {
  const WohnwertKarte({super.key, required this.wert});

  final Map<String, dynamic> wert;

  @override
  Widget build(BuildContext context) {
    if (wert.isEmpty) return const SizedBox.shrink();
    final sterne = (wert['sterne'] as num?)?.toDouble() ?? 0;
    final anzahl = Zustand.zahl(wert['bewertungen']);
    return ExpansionTile(
      key: const Key('wohnwert'),
      leading: CircleAvatar(
        backgroundColor: Neon.pink.withValues(alpha: 0.25),
        child: Text('${Zustand.zahl(wert['gesamt'])}'),
      ),
      title: Text(
        '${context.t('Wohnwert')} · ${context.t('${wert['stufe']}')}',
      ),
      subtitle: anzahl > 0
          ? Text('${sterne.toStringAsFixed(1)} ★ ($anzahl)')
          : null,
      children: [
        for (final t in Zustand.liste(wert['teile']))
          ListTile(
            dense: true,
            title: Text(context.t('${t['name']}')),
            subtitle: LinearProgressIndicator(
              value: Zustand.zahl(t['max']) == 0
                  ? 0
                  : Zustand.zahl(t['punkte']) / Zustand.zahl(t['max']),
            ),
            trailing: Text('${t['punkte']}/${t['max']}'),
          ),
        Wrap(
          spacing: 4,
          children: [
            for (final b in Zustand.liste(wert['bereiche']))
              Chip(
                avatar: Icon(
                  b['da'] == true ? Icons.check : Icons.close,
                  size: 16,
                  color: b['da'] == true ? Neon.gruen : Neon.pink,
                ),
                label: Text(context.t('${b['name']}')),
              ),
          ],
        ),
        for (final tipp in (wert['tipps'] as List? ?? const []))
          ListTile(
            dense: true,
            leading: const Icon(Icons.lightbulb_outline, color: Neon.pink),
            title: Text(context.t('$tipp')),
          ),
        for (final z in Zustand.liste(wert['ziele']))
          CheckboxListTile(
            dense: true,
            value: z['erreicht'] == true,
            onChanged: null,
            title: Text(context.t('${z['name']}')),
            secondary: Text('${context.geld(Zustand.zahl(z['belohnung']))}'),
          ),
      ],
    );
  }
}
