import 'package:flutter/material.dart';

import '../kern/nivos.dart';
import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Sends one change of the hall (`kino_aendern` in PROTOCOL.md of the game).
void kinoAendern(
  Nivos n,
  String aktion, [
  Map<String, Object?> mehr = const {},
]) => n.anfragen('kino_aendern', {
  'aenderung': {'aktion': aktion, ...mehr},
});

/// The title, or the video id as long as nobody has seen the film start.
String filmTitel(Map<String, dynamic> film) {
  final titel = '${film['titel'] ?? ''}';
  return titel.isEmpty ? 'YouTube · ${film['video']}' : titel;
}

/// The films after the running one; drag to reorder.
class KinoListe extends StatelessWidget {
  const KinoListe({super.key, required this.darf});
  final bool darf;

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final filme = Zustand.liste(n.zustand.kino['liste']);
    if (filme.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          title: Text(
            '${context.t('Playlist')} · ${filme.length}',
            style: pixelStil(Neon.cyan, groesse: 13),
          ),
          trailing: IconButton(
            key: const Key('kino_leeren'),
            tooltip: context.t('Playlist leeren'),
            icon: const Icon(Icons.delete_sweep),
            onPressed: darf ? () => kinoAendern(n, 'liste_leeren') : null,
          ),
        ),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorderItem: (von, nach) => kinoAendern(n, 'liste_verschieben', {
            'nummer': filme[von]['nummer'],
            'nach': nach,
          }),
          children: [
            for (final (i, f) in filme.indexed) _eintrag(context, n, i, f),
          ],
        ),
      ],
    );
  }

  Widget _eintrag(
    BuildContext context,
    Nivos n,
    int i,
    Map<String, dynamic> f,
  ) {
    final id = Zustand.zahl(f['nummer']);
    return ListTile(
      key: Key('kino_eintrag_$id'),
      leading: ReorderableDragStartListener(
        index: i,
        enabled: darf,
        child: const Icon(Icons.drag_handle),
      ),
      title: Text(filmTitel(f), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${context.t('von')} ${f['von']}'),
      trailing: IconButton(
        key: Key('kino_weg_$id'),
        icon: const Icon(Icons.close),
        onPressed: darf
            ? () => kinoAendern(n, 'liste_entfernen', {'nummer': id})
            : null,
      ),
    );
  }
}

/// Who sits in the hall; the host shares control and invites into a private hall.
class KinoLeute extends StatefulWidget {
  const KinoLeute({super.key});

  @override
  State<KinoLeute> createState() => _KinoLeuteState();
}

class _KinoLeuteState extends State<KinoLeute> {
  final _eingeladen = <String>{};

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final k = z.kino;
    final chef = k['gastgeber'] == z.ich;
    final privat = k['privat'] == true;
    final leute = Zustand.liste(k['leute']);
    final da = {for (final l in leute) '${l['id']}'};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          title: Text(
            '${context.t('Im Saal')} · ${leute.length}',
            style: pixelStil(Neon.cyan, groesse: 13),
          ),
        ),
        for (final l in leute) _gast(context, n, l, chef),
        if (chef) ...[
          SwitchListTile(
            key: const Key('kino_alle'),
            title: Text(context.t('Alle dürfen steuern')),
            value: k['alle_steuern'] == true,
            onChanged: (an) => kinoAendern(n, 'rechte', {'alle': an}),
          ),
          SwitchListTile(
            key: const Key('kino_privat'),
            title: Text(context.t('Privater Saal')),
            subtitle: Text(context.t('Neue Gäste brauchen eine Einladung.')),
            value: privat,
            onChanged: (an) => kinoAendern(n, 'privat', {'an': an}),
          ),
          if (privat)
            for (final s in z.spieler)
              if (!da.contains('${s['id']}')) _einladung(context, n, s),
        ],
      ],
    );
  }

  Widget _gast(
    BuildContext context,
    Nivos n,
    Map<String, dynamic> gast,
    bool chef,
  ) {
    final host = gast['id'] == n.zustand.kino['gastgeber'];
    return ListTile(
      dense: true,
      leading: Icon(host ? Icons.star : Icons.person, color: Neon.gelb),
      title: Text('${gast['name']}'),
      subtitle: host ? Text(context.t('Gastgeber')) : null,
      trailing: chef && !host
          ? IconButton(
              key: Key('kino_gastgeber_${gast['id']}'),
              tooltip: context.t('Zum Gastgeber machen'),
              icon: const Icon(Icons.star_border),
              onPressed: () =>
                  kinoAendern(n, 'gastgeber', {'spieler': gast['id']}),
            )
          : null,
    );
  }

  Widget _einladung(BuildContext context, Nivos n, Map<String, dynamic> s) {
    final id = '${s['id']}';
    final schon = _eingeladen.contains(id);
    return ListTile(
      dense: true,
      leading: const Icon(Icons.person_add),
      title: Text('${s['name']}'),
      trailing: TextButton(
        key: Key('kino_einladen_$id'),
        onPressed: schon
            ? null
            : () {
                kinoAendern(n, 'einlassen', {'spieler': id});
                setState(() => _eingeladen.add(id));
              },
        child: Text(context.t(schon ? 'Eingeladen' : 'Einladen')),
      ),
    );
  }
}
