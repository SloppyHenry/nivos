import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Templates of the chosen home (`stand.vorlagen`): save the furnishing, check what a template
/// would need here, apply it (buying what the storage lacks), share it with a contact, delete
/// it; style packages from the catalog (`katalog.pakete`) to buy and apply. The last report
/// (`stand.bericht`) shows what was missing or did not fit. The game decides everything.
class VorlagenKarte extends StatelessWidget {
  const VorlagenKarte({super.key, required this.w, required this.aendern});

  final Map<String, dynamic> w;
  final void Function(Map<String, Object?>) aendern;

  @override
  Widget build(BuildContext context) {
    final z = context.zustand;
    final vorlagen = Zustand.liste(w['vorlagen']);
    final pakete = Zustand.liste(z.einrichtung.katalog['pakete']);
    final bericht = Zustand.karte(w['bericht']);
    final kontakte = z.kontakte.where((k) => k['art'] == 'spieler').toList();
    return ExpansionTile(
      key: const Key('vorlagen'),
      leading: const Icon(Icons.layers_outlined, color: Neon.cyan),
      title: Text(context.t('Vorlagen')),
      subtitle: Text('${vorlagen.length} ${context.t('gespeichert')}'),
      children: [
        ListTile(
          dense: true,
          title: Text(context.t('Einrichtung als Vorlage speichern')),
          trailing: FilledButton.tonal(
            key: const Key('vorlage_speichern'),
            onPressed: () => aendern({
              'art': 'vorlage_speichern',
              'name': 'Vorlage ${vorlagen.length + 1}',
            }),
            child: Text(context.t('Speichern')),
          ),
        ),
        for (final v in vorlagen) _vorlage(context, v, kontakte),
        if (bericht.isNotEmpty) _bericht(context, bericht),
        for (final p in pakete)
          ListTile(
            dense: true,
            leading: const Icon(Icons.style_outlined),
            title: Text('${p['name']}'),
            subtitle: Text(
              '${context.geld(Zustand.zahl(p['preis']))} · ${context.t('Stil-Paket')}',
            ),
            trailing: Wrap(
              spacing: 4,
              children: [
                TextButton(
                  key: Key('paket_kaufen_${p['id']}'),
                  onPressed: () =>
                      aendern({'art': 'paket_kaufen', 'paket': p['id']}),
                  child: Text(context.t('Kaufen')),
                ),
                TextButton(
                  onPressed: () => aendern({
                    'art': 'vorlage_anwenden',
                    'paket': p['id'],
                    'kaufen': true,
                  }),
                  child: Text(context.t('Anwenden')),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _vorlage(
    BuildContext context,
    Map<String, dynamic> v,
    List<Map<String, dynamic>> kontakte,
  ) {
    final name = '${v['name']}';
    return ListTile(
      key: Key('vorlage_$name'),
      dense: true,
      title: Text(name),
      subtitle: Text(
        '${Zustand.liste(v['moebel']).length} ${context.t('Möbel')}',
      ),
      trailing: Wrap(
        spacing: 2,
        children: [
          TextButton(
            key: Key('vorlage_pruefen_$name'),
            onPressed: () => aendern({
              'art': 'vorlage_anwenden',
              'name': name,
              'probe': true,
            }),
            child: Text(context.t('Prüfen')),
          ),
          TextButton(
            key: Key('vorlage_anwenden_$name'),
            onPressed: () => aendern({
              'art': 'vorlage_anwenden',
              'name': name,
              'kaufen': true,
            }),
            child: Text(context.t('Anwenden')),
          ),
          PopupMenuButton<String>(
            key: Key('vorlage_mehr_$name'),
            onSelected: (an) => an.isEmpty
                ? aendern({'art': 'vorlage_loeschen', 'name': name})
                : aendern({'art': 'vorlage_teilen', 'name': name, 'an': an}),
            itemBuilder: (_) => [
              PopupMenuItem(value: '', child: Text(context.t('Löschen'))),
              for (final k in kontakte)
                PopupMenuItem(
                  value: '${k['id']}',
                  child: Text(
                    '${context.t('Teilen mit')} ${k['name'] ?? k['id']}',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bericht(BuildContext context, Map<String, dynamic> b) {
    final fehlt = Zustand.liste(b['fehlend']).map((f) => '${f['teil']}');
    final passt = (b['passt_nicht'] as List? ?? const []).join(', ');
    return ListTile(
      key: const Key('vorlage_bericht'),
      dense: true,
      leading: const Icon(Icons.fact_check_outlined, color: Neon.gruen),
      title: Text(
        '${context.t('Gesetzt')} ${b['gesetzt']} · ${context.t('aus dem Lager')} '
        '${b['aus_lager']} · ${context.t('gekauft')} ${b['gekauft']}',
      ),
      subtitle: Text(
        [
          if (fehlt.isNotEmpty)
            '${context.t('Fehlt')} (${context.geld(Zustand.zahl(b['fehlend_preis']))}): ${fehlt.join(', ')}',
          if (passt.isNotEmpty) '${context.t('Passt nicht')}: $passt',
        ].join('\n'),
      ),
    );
  }
}
