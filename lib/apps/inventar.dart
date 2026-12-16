import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// What you carry: stacks with their sale value; sell one piece or throw it away. The same
/// actions as the inventory in the game (I).
class InventarApp extends StatelessWidget {
  const InventarApp({super.key});

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final posten = Zustand.liste(z.leben['inventar']);
    void aktion(String was, Object? id) => n.anfragen('gegenstand_aktion', {
      'aktion': was,
      'gegenstand': id,
      'anzahl': 1,
    });
    final wert = posten.fold<int>(
      0,
      (s, p) => s + Zustand.zahl(p['preis']) * Zustand.zahl(p['anzahl']),
    );
    return ListView(
      children: [
        if (z.fehler.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.info_outline, color: Neon.pink),
            title: Text(z.fehler),
          ),
        ListTile(
          title: Text('${posten.length} / 12 ${context.t('Plätze')}'),
          subtitle: Text('${context.t('Wert')}: $wert CR'),
        ),
        if (posten.isEmpty)
          ListTile(title: Text(context.t('Du trägst nichts bei dir.'))),
        for (final p in posten)
          ListTile(
            key: Key('posten_${p['id']}'),
            leading: CircleAvatar(
              backgroundColor: Neon.cyan.withValues(alpha: 0.18),
              child: Text('${Zustand.zahl(p['anzahl'])}'),
            ),
            title: Text('${p['name'] ?? p['id']}'),
            subtitle: Text(
              Zustand.zahl(p['preis']) > 0
                  ? '${Zustand.zahl(p['preis'])} CR ${context.t('pro Stück')}'
                  : context.t('Unverkäuflich'),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (Zustand.zahl(p['preis']) > 0)
                  IconButton(
                    key: Key('verkaufen_${p['id']}'),
                    tooltip: context.t('Verkaufen'),
                    icon: const Icon(Icons.sell, color: Neon.gruen),
                    onPressed: () => aktion('verkaufen', p['id']),
                  ),
                IconButton(
                  key: Key('wegwerfen_${p['id']}'),
                  tooltip: context.t('Wegwerfen'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => aktion('wegwerfen', p['id']),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
