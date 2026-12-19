import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/register.dart';
import '../os/umgebung.dart';

/// Install and remove apps; the server checks money and unlocks and books the price.
class StoreApp extends StatelessWidget {
  const StoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    return ListView(
      children: [
        ListTile(title: Text('${context.t('Geld')}: ${context.geld(z.bar)}')),
        if (z.fehler.isNotEmpty) ListTile(title: Text(z.fehler)),
        for (final a in z.angebot)
          if (a['system'] != true && apps.containsKey(a['id']))
            ListTile(
              leading: Icon(apps[a['id']]!.symbol),
              title: Text(context.t('${a['name']}')),
              subtitle: Text(_preis(context, a)),
              trailing: FilledButton.tonal(
                key: Key('store_${a['id']}'),
                onPressed: () => n.anfragen('app_aendern', {
                  'app': a['id'],
                  'installieren': z.installiert.contains(a['id']) ? 0 : 1,
                }),
                child: Text(
                  context.t(
                    z.installiert.contains(a['id'])
                        ? 'Entfernen'
                        : 'Installieren',
                  ),
                ),
              ),
            ),
      ],
    );
  }

  String _preis(BuildContext context, Map<String, dynamic> a) {
    if (context.zustand.gekauft('${a['id']}')) return context.t('Gekauft');
    final preis = Zustand.zahl(a['preis']);
    final ab = Zustand.zahl(a['min_ansehen']);
    return [
      preis == 0 ? context.t('Kostenlos') : context.geld(preis),
      if (ab > 0) '${context.t('ab Ansehen')} $ab',
    ].join(' · ');
  }
}
