import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Collecting (`stand.sammlung`): the daily offer to buy into the storage, progress per style
/// and the trophies of the furnishing goals. The game decides; the buy button sends `tageskauf`.
class SammlungKarte extends StatelessWidget {
  const SammlungKarte({super.key, required this.w, required this.aendern});

  final Map<String, dynamic> w;
  final void Function(Map<String, Object?>) aendern;

  @override
  Widget build(BuildContext context) {
    final s = Zustand.karte(w['sammlung']);
    if (s.isEmpty) return const SizedBox.shrink();
    return ExpansionTile(
      key: const Key('sammlung'),
      leading: const Icon(
        Icons.collections_bookmark_outlined,
        color: Neon.gelb,
      ),
      title: Text(context.t('Sammlung')),
      subtitle: Text('${s['besessen']} / ${s['gesamt']}'),
      children: [
        for (final o in Zustand.liste(s['tagesangebot']))
          ListTile(
            key: Key('tagesangebot_${o['teil']}'),
            dense: true,
            leading: Icon(
              o['selten'] == true ? Icons.star : Icons.local_offer_outlined,
            ),
            title: Text('${o['name']}'),
            subtitle: Text(
              '${context.geld(Zustand.zahl(o['preis']))} (${context.t('statt')} ${o['normal']})',
            ),
            trailing: FilledButton.tonal(
              key: Key('tageskauf_${o['teil']}'),
              onPressed: o['gekauft'] == true
                  ? null
                  : () => aendern({'art': 'tageskauf', 'teil': o['teil']}),
              child: Text(
                context.t(o['gekauft'] == true ? 'Gekauft' : 'Kaufen'),
              ),
            ),
          ),
        for (final st in Zustand.liste(s['stile']))
          ListTile(
            dense: true,
            title: Text('${st['stil']}'),
            trailing: Text('${st['besessen']} / ${st['gesamt']}'),
          ),
        for (final t in Zustand.liste(s['trophaeen']))
          ListTile(
            key: Key('trophae_${t['id']}'),
            dense: true,
            leading: Icon(
              t['erreicht'] == true
                  ? Icons.emoji_events
                  : Icons.emoji_events_outlined,
              color: t['erreicht'] == true ? Neon.gruen : null,
            ),
            title: Text('${t['name']}'),
            subtitle: Text('→ ${t['stueck']}'),
          ),
      ],
    );
  }
}
