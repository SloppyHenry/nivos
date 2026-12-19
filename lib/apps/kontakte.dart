import 'package:flutter/material.dart';

import '../os/umgebung.dart';
import 'nachrichten.dart';

/// Contacts (players, NPCs and residents with their relationship) and the directory of players on this server.
class KontakteApp extends StatefulWidget {
  const KontakteApp({super.key});

  @override
  State<KontakteApp> createState() => _KontakteAppState();
}

class _KontakteAppState extends State<KontakteApp> {
  bool _gefragt = false;
  String? _chat;

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    if (!_gefragt) {
      _gefragt = true;
      n.anfragen('spieler_liste');
    }
    if (_chat != null) {
      return Gespraech(
        mit: _chat!,
        zurueck: () => setState(() => _chat = null),
      );
    }
    final gemerkt = {for (final k in z.kontakte) '${k['id']}'};
    void aendern(Object? id, bool merken) => n.anfragen('kontakt_aendern', {
      'kontakt': id,
      'merken': merken ? 1 : 0,
    });
    return ListView(
      children: [
        if (z.fehler.isNotEmpty) ListTile(title: Text(z.fehler)),
        for (final k in z.kontakte)
          ListTile(
            leading: Icon(
              switch (k['art']) {
                'npc' => Icons.storefront,
                'bewohner' => Icons.emoji_people,
                _ => Icons.person,
              },
              color: k['online'] == true
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
            title: Text('${k['name'] ?? k['id']}'),
            subtitle: Text(
              [
                '${k['rolle'] ?? context.t('Mitspieler')}',
                if (k['online'] == true) 'online',
                if (k['ansehen'] != null) '${context.t('Ruf')} ${k['ansehen']}',
              ].join(' · '),
            ),
            onTap: k['art'] == 'spieler'
                ? () => setState(() => _chat = '${k['id']}')
                : null,
            // Residents come and go with the relationship; the game keeps them.
            trailing: k['art'] == 'bewohner'
                ? null
                : IconButton(
                    key: Key('weg_${k['id']}'),
                    icon: const Icon(Icons.person_remove),
                    onPressed: () => aendern(k['id'], false),
                  ),
          ),
        ListTile(
          title: Text(context.t('Mitspieler')),
          trailing: IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => n.anfragen('spieler_liste'),
          ),
        ),
        for (final s in z.spieler)
          if (!gemerkt.contains('${s['id']}'))
            ListTile(
              dense: true,
              title: Text('${s['name']}'),
              subtitle: s['online'] == true ? const Text('online') : null,
              trailing: TextButton(
                key: Key('dazu_${s['id']}'),
                onPressed: () => aendern(s['id'], true),
                child: Text(context.t('Hinzufügen')),
              ),
            ),
      ],
    );
  }
}
