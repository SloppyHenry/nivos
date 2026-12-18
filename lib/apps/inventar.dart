import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// What you carry: stacks with their sale value; sell one piece or throw it away. The same
/// actions as the inventory in the game (I). Below, the collection: clothes and records bought
/// in the shops, which stay yours.
class InventarApp extends StatefulWidget {
  const InventarApp({super.key});

  @override
  State<InventarApp> createState() => _InventarState();
}

class _InventarState extends State<InventarApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final n = context.nivos;
      // Names of the collection come with the shops' goods.
      if (n.zustand.sammlung.isNotEmpty && n.zustand.laeden.isEmpty) {
        n.leiseAnfragen('laeden_holen');
      }
    });
  }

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
        if (z.sammlung.isNotEmpty) ..._sammlung(context, z),
      ],
    );
  }

  /// `bomber_lila` → `Bomber lila` while the shops' names are not there.
  static String _lesbar(String id) {
    final t = id.replaceAll('_', ' ');
    return t.isEmpty ? t : '${t[0].toUpperCase()}${t.substring(1)}';
  }

  List<Widget> _sammlung(BuildContext context, Zustand z) {
    final waren = z.waren;
    return [
      ListTile(
        key: const Key('sammlung'),
        title: Text(
          context.t('Sammlung'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Text(context.t('Kleidung und Platten aus den Läden')),
      ),
      for (final id in z.sammlung)
        ListTile(
          key: Key('sammlung_$id'),
          dense: true,
          leading: Icon(switch (waren[id]?['art']) {
            'platte' => Icons.album,
            'kleidung' => Icons.checkroom,
            _ => Icons.style,
          }, color: Neon.pink),
          title: Text('${waren[id]?['name'] ?? _lesbar(id)}'),
        ),
    ];
  }
}
