import 'package:flutter/material.dart';

import '../os/thema.dart';
import '../os/umgebung.dart';

/// Visits of the own home: who may come in (only me, contacts, everyone), who rings at the
/// door now (open it from the phone), inviting a contact and ringing at a contact's home. The game decides; this only asks.
class BesuchKarte extends StatelessWidget {
  const BesuchKarte({super.key, required this.recht});

  /// The stored right of the home (`stand.besuch`).
  final String recht;

  @override
  Widget build(BuildContext context) {
    final z = context.zustand;
    final n = context.nivos;
    final spieler = z.kontakte.where((k) => k['art'] == 'spieler').toList();
    return ExpansionTile(
      key: const Key('besuch'),
      leading: Icon(
        Icons.doorbell_outlined,
        color: z.einrichtung.klingeln.isEmpty ? Neon.textMatt : Neon.pink,
      ),
      title: Text(context.t('Besuch')),
      subtitle: z.einrichtung.klingeln.isEmpty
          ? null
          : Text(
              '${z.einrichtung.klingeln.first['besucher_name']} '
              '${context.t('klingelt')}',
            ),
      initiallyExpanded: z.einrichtung.klingeln.isNotEmpty,
      children: [
        for (final k in z.einrichtung.klingeln)
          ListTile(
            key: Key('klingel_${k['besucher']}'),
            leading: const Icon(Icons.notifications_active, color: Neon.pink),
            title: Text('${k['besucher_name']} ${context.t('klingelt')}'),
            trailing: FilledButton(
              key: Key('oeffnen_${k['besucher']}'),
              onPressed: () => n.anfragen('besuch', {
                'aktion': 'einlassen',
                'besucher': k['besucher'],
              }),
              child: Text(context.t('Türöffner')),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: SegmentedButton<String>(
            key: const Key('besuch_recht'),
            segments: [
              ButtonSegment(
                value: 'nur_ich',
                label: Text(context.t('Nur ich')),
              ),
              ButtonSegment(
                value: 'kontakte',
                label: Text(context.t('Kontakte')),
              ),
              ButtonSegment(value: 'alle', label: Text(context.t('Alle'))),
            ],
            selected: {recht.isEmpty ? 'kontakte' : recht},
            onSelectionChanged: (s) =>
                n.anfragen('besuch', {'aktion': 'recht', 'wert': s.first}),
          ),
        ),
        for (final k in spieler)
          ListTile(
            dense: true,
            leading: const Icon(Icons.person_outline),
            title: Text('${k['name'] ?? k['id']}'),
            trailing: Wrap(
              spacing: 4,
              children: [
                TextButton(
                  key: Key('einladen_${k['id']}'),
                  onPressed: () => n.anfragen('besuch', {
                    'aktion': 'einlassen',
                    'besucher': k['id'],
                  }),
                  child: Text(context.t('Einladen')),
                ),
                TextButton(
                  key: Key('klingeln_${k['id']}'),
                  onPressed: () => n.anfragen('besuch', {
                    'aktion': 'klingeln',
                    'besitzer': k['id'],
                  }),
                  child: Text(context.t('Klingeln')),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
