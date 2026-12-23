import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';
import 'moebel_bild.dart';

/// Which apartment is furnished: the home is; bought apartments are listed with a note.
class WohnungWahl extends StatelessWidget {
  const WohnungWahl({
    super.key,
    required this.wohnungen,
    required this.adresse,
    required this.waehlen,
  });

  final List<Map<String, dynamic>> wohnungen;

  /// The chosen home (`''` = where one lives).
  final String adresse;
  final void Function(String adresse) waehlen;

  @override
  Widget build(BuildContext context) {
    if (wohnungen.length < 2) return const SizedBox.shrink();
    final jetzt = wohnungen.firstWhere(
      (w) => '${w['adresse']}' == adresse,
      orElse: () => wohnungen.first,
    );
    return ExpansionTile(
      key: const Key('wohnungen'),
      leading: const Icon(Icons.home, color: Neon.gruen),
      title: Text(context.t('${jetzt['name']}')),
      subtitle: Text('${wohnungen.length} ${context.t('Wohnungen')}'),
      children: [
        for (final w in wohnungen)
          ListTile(
            key: Key('wohnung_${w['adresse']}'),
            dense: true,
            enabled: w['einrichtbar'] == true,
            selected: '${w['adresse']}' == adresse,
            leading: Icon(
              w['einrichtbar'] == true
                  ? Icons.chair_outlined
                  : Icons.lock_outline,
            ),
            title: Text(context.t('${w['name']}')),
            subtitle: w['einrichtbar'] == true
                ? null
                : Text(
                    context.t('Vermietet: erst bei Eigenbedarf einrichtbar'),
                  ),
            onTap: w['einrichtbar'] == true
                ? () => waehlen('${w['adresse']}')
                : null,
          ),
      ],
    );
  }
}

/// The piece being placed or moved: green with the price or "aus dem Lager", red with the
/// reason of the game; turn, cancel and place.
class GeistLeiste extends StatelessWidget {
  const GeistLeiste({
    super.key,
    required this.geist,
    required this.ok,
    required this.grund,
    required this.kosten,
    required this.drehen,
    required this.abbrechen,
    required this.setzen,
  });

  final Map<String, dynamic> geist;
  final bool? ok;
  final String grund;
  final int kosten;
  final VoidCallback drehen;
  final VoidCallback abbrechen;
  final VoidCallback setzen;

  @override
  Widget build(BuildContext context) {
    final text = ok == null
        ? context.t('Prüfe …')
        : ok!
        ? (geist['uid'] != null
              ? context.t('Passt hier')
              : kosten > 0
              ? '${context.t('Passt hier')} · ${context.geld(kosten)}'
              : '${context.t('Passt hier')} · ${context.t('aus dem Lager')}')
        : grund;
    return Card(
      key: const Key('geist'),
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              text,
              key: const Key('geist_text'),
              style: TextStyle(
                color: ok == null
                    ? Neon.textMatt
                    : (ok! ? Neon.gruen : Neon.pink),
              ),
            ),
            Text(
              context.t('Tippe oder zieh auf dem Plan, um es zu verschieben'),
              style: const TextStyle(fontSize: 11, color: Neon.textMatt),
            ),
            Row(
              children: [
                IconButton(
                  key: const Key('geist_drehen'),
                  onPressed: drehen,
                  icon: const Icon(Icons.rotate_right),
                ),
                const Spacer(),
                TextButton(
                  onPressed: abbrechen,
                  child: Text(context.t('Abbrechen')),
                ),
                FilledButton(
                  key: const Key('geist_setzen'),
                  onPressed: ok == true ? setzen : null,
                  child: Text(
                    geist['uid'] != null
                        ? context.t('Hier abstellen')
                        : context.t('Setzen'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The selected piece: move, turn, store, sell (wall pieces only store and sell here).
class StueckLeiste extends StatelessWidget {
  const StueckLeiste({
    super.key,
    required this.stueck,
    required this.verschieben,
    required this.drehen,
    required this.einlagern,
    required this.verkaufen,
    this.an = false,
    this.schalten,
  });

  final Map<String, dynamic> stueck;
  final VoidCallback verschieben;
  final VoidCallback drehen;
  final VoidCallback einlagern;
  final VoidCallback verkaufen;

  /// Lamps, TVs and radios: switched on, and the switch (null for other pieces).
  final bool an;
  final VoidCallback? schalten;

  @override
  Widget build(BuildContext context) {
    final boden = stueck['montage'] != 'wand';
    return Card(
      key: const Key('stueck'),
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          ListTile(
            leading: MoebelBild('${stueck['teil']}', groesse: 44),
            title: Text('${stueck['name']}'),
            subtitle: Text(
              '${context.t('Verkauf')}: ${context.geld(Zustand.zahl(stueck['erloes']))}',
            ),
          ),
          Wrap(
            spacing: 6,
            children: [
              if (schalten != null)
                FilledButton.icon(
                  key: const Key('stueck_schalten'),
                  onPressed: schalten,
                  icon: Icon(an ? Icons.power_settings_new : Icons.power),
                  label: Text(context.t(an ? 'Ausschalten' : 'Einschalten')),
                ),
              if (boden)
                OutlinedButton.icon(
                  key: const Key('stueck_verschieben'),
                  onPressed: verschieben,
                  icon: const Icon(Icons.open_with),
                  label: Text(context.t('Verschieben')),
                ),
              if (boden)
                OutlinedButton.icon(
                  key: const Key('stueck_drehen'),
                  onPressed: drehen,
                  icon: const Icon(Icons.rotate_right),
                  label: Text(context.t('Drehen')),
                ),
              FilledButton.tonal(
                key: const Key('stueck_einlagern'),
                onPressed: einlagern,
                child: Text(context.t('Einlagern')),
              ),
              FilledButton.tonal(
                key: const Key('stueck_verkaufen'),
                onPressed: verkaufen,
                child: Text(context.t('Verkaufen')),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Wall or floor surfaces with their price; the current one is ticked.
class FlaechenWahl extends StatelessWidget {
  const FlaechenWahl({
    super.key,
    required this.art,
    required this.w,
    required this.aendern,
  });

  final String art;
  final Map<String, dynamic> w;
  final void Function(Map<String, Object?>) aendern;

  @override
  Widget build(BuildContext context) {
    final id = '${w[art]}';
    final wahl = Zustand.liste(w['oberflaechen']).where((o) => o['art'] == art);
    return ExpansionTile(
      key: Key('flaechen_$art'),
      title: Text(art == 'wand' ? context.t('Wand') : context.t('Boden')),
      subtitle: Text('${w['${art}_name'] ?? w[art]}'),
      children: [
        for (final o in wahl)
          ListTile(
            key: Key('flaeche_${o['id']}'),
            dense: true,
            title: Text('${o['name']}'),
            trailing: o['id'] == id
                ? const Icon(Icons.check, color: Neon.gruen)
                : Text('${context.geld(Zustand.zahl(o['preis']))}'),
            onTap: o['id'] == id
                ? null
                : () => aendern({'art': 'oberflaeche', 'oberflaeche': o['id']}),
          ),
      ],
    );
  }
}

/// The station the radios of the home play; shown while a radio is in the room.
class SenderWahl extends StatelessWidget {
  const SenderWahl({
    super.key,
    required this.sender,
    required this.aktuell,
    required this.waehlen,
  });

  /// Stations of the music catalog `[{id, name}]`.
  final List<Map<String, dynamic>> sender;
  final String aktuell;
  final void Function(String id) waehlen;

  @override
  Widget build(BuildContext context) {
    if (sender.isEmpty) return const SizedBox.shrink();
    return ListTile(
      key: const Key('sender_wahl'),
      leading: const Icon(Icons.radio, color: Neon.pink),
      title: Text(context.t('Radio in der Wohnung')),
      trailing: DropdownButton<String>(
        value: sender.any((s) => s['id'] == aktuell) ? aktuell : null,
        hint: Text(context.t('Sender')),
        onChanged: (id) => id == null ? null : waehlen(id),
        items: [
          for (final s in sender)
            DropdownMenuItem(value: '${s['id']}', child: Text('${s['name']}')),
        ],
      ),
    );
  }
}
