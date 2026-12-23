import 'package:flutter/material.dart';

import '../os/umgebung.dart';

/// Conversations with players; messages from NPCs are read-only.
class NachrichtenApp extends StatefulWidget {
  const NachrichtenApp({super.key});

  @override
  State<NachrichtenApp> createState() => _NachrichtenAppState();
}

class _NachrichtenAppState extends State<NachrichtenApp> {
  String? _mit;

  @override
  Widget build(BuildContext context) {
    final z = context.zustand;
    if (_mit != null) {
      return Gespraech(mit: _mit!, zurueck: () => setState(() => _mit = null));
    }
    // Newest conversation first, then player contacts without messages.
    final partner = <String>{
      for (final m in z.nachrichten.reversed) '${m['mit']}',
      for (final k in z.kontakte)
        if (k['art'] == 'spieler') '${k['id']}',
    };
    if (partner.isEmpty) {
      return Center(child: Text(context.t('Noch keine Nachrichten')));
    }
    return ListView(
      children: [
        for (final p in partner)
          ListTile(
            key: Key('chat_$p'),
            title: Text(nameVon(context, p)),
            subtitle: Text(
              z.nachrichten
                      .where((m) => m['mit'] == p)
                      .map((m) => '${m['text']}')
                      .lastOrNull ??
                  '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: z.ungelesen(p) > 0
                ? Badge(label: Text('${z.ungelesen(p)}'))
                : null,
            onTap: () => setState(() => _mit = p),
          ),
      ],
    );
  }
}

String nameVon(BuildContext context, String id) {
  final z = context.zustand;
  for (final k in z.kontakte) {
    if (k['id'] == id) return '${k['name'] ?? id}';
  }
  return z.namen[id] ?? id;
}

/// One conversation. Only players (not NPCs or the system) can be answered.
class Gespraech extends StatefulWidget {
  const Gespraech({super.key, required this.mit, required this.zurueck});
  final String mit;
  final VoidCallback zurueck;

  @override
  State<Gespraech> createState() => _GespraechState();
}

class _GespraechState extends State<Gespraech> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _senden() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    context.nivos.anfragen('nachricht_senden', {
      'an': widget.mit,
      'text': text,
    });
    _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final mit = widget.mit;
    if (z.ungelesen(mit) > 0) {
      // Marked locally at once so it is asked only once.
      z.gelesen = {...z.gelesen, mit: 1 << 52};
      n.anfragen('post_gelesen', {'mit': mit});
    }
    final lauf = z.nachrichten.where((m) => m['mit'] == mit).toList();
    final antwortbar =
        mit != 'system' &&
        mit != 'markt' &&
        !mit.startsWith('npc:') &&
        !mit.startsWith('bew:');
    final farben = Theme.of(context).colorScheme;
    return Column(
      children: [
        ListTile(
          leading: IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: widget.zurueck,
          ),
          title: Text(nameVon(context, mit)),
        ),
        if (z.fehler.isNotEmpty) Text(z.fehler),
        Expanded(
          child: ListView(
            reverse: true,
            padding: const EdgeInsets.all(10),
            children: [
              for (final m in lauf.reversed)
                Align(
                  alignment: m['von'] == mit
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    padding: const EdgeInsets.all(10),
                    constraints: const BoxConstraints(maxWidth: 280),
                    decoration: ShapeDecoration(
                      color: m['von'] == mit
                          ? farben.surfaceContainerHighest
                          : farben.primaryContainer,
                      shape: BeveledRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text('${m['text']}'),
                  ),
                ),
            ],
          ),
        ),
        if (antwortbar)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('text'),
                    controller: _text,
                    maxLength: 300,
                    decoration: InputDecoration(
                      hintText: context.t('Nachricht'),
                      counterText: '',
                    ),
                    onSubmitted: (_) => _senden(),
                  ),
                ),
                IconButton(
                  key: const Key('senden'),
                  icon: const Icon(Icons.send),
                  onPressed: _senden,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
