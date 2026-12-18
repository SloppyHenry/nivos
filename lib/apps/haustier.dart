import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/symbole.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';
import 'eauto.dart';

/// [feld] (`hunger` or `zuneigung`) of pet [tier] counted on from its `zeit` with the rates the
/// server sent (`<feld>_pro_stunde`), within 0–100. Display only; the server settles.
double tierWert(Map<String, dynamic> tier, String feld, DateTime jetzt) {
  final wert = (tier[feld] as num? ?? 0).toDouble();
  final rate = (tier['${feld}_pro_stunde'] as num? ?? 0).toDouble();
  final zeit = tier['zeit'];
  if (zeit is! num || rate == 0) return wert.clamp(0, 100).toDouble();
  final stunden = (jetzt.millisecondsSinceEpoch / 1000 - zeit) / 3600;
  return (wert + rate * (stunden < 0 ? 0 : stunden)).clamp(0, 100).toDouble();
}

/// Moods as the server names them: text and colour.
const _launen = {
  'froh': ('froh', Neon.gruen),
  'zufrieden': ('zufrieden', Neon.cyan),
  'hungrig': ('hungrig', Neon.gelb),
  'traurig': ('traurig', Neon.pink),
};

const _mitnahme = {
  'leine': 'an der Leine',
  'frei': 'läuft frei mit',
  'schulter': 'auf der Schulter',
};

/// Your pets: how they are, feed them, rename them, take one along or leave it at home.
/// Adopting, petting and giving away stay in the game.
class HaustierApp extends StatefulWidget {
  const HaustierApp({super.key});

  @override
  State<HaustierApp> createState() => _HaustierState();
}

class _HaustierState extends State<HaustierApp> with Sekundentakt {
  @override
  void beimOeffnen() => context.nivos.anfragen('haustier_holen');

  void _aendern(Map<String, dynamic> tier, String aktion, [String? wert]) =>
      context.nivos.anfragen('haustier_aendern', {
        'tier': tier['id'],
        'aktion': aktion,
        'wert': ?wert,
      });

  /// Name of a food item: from the inventory, else the known names.
  String _futterName(BuildContext context, String id) {
    final p = Zustand.liste(context.zustand.leben['inventar'])
        .where((p) => p['id'] == id)
        .firstOrNull;
    return '${p?['name'] ?? context.t(id == 'leckerli' ? 'Leckerli' : 'Tierfutter')}';
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final tiere = z.tierListe;
    final vorrat = Zustand.karte(z.tiere['vorrat']);
    final max = Zustand.zahl(z.tiere['max']);
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        if (z.fehler.isNotEmpty)
          ListTile(
            key: const Key('tier_fehler'),
            leading: const Icon(Icons.info_outline, color: Neon.pink),
            title: Text(z.fehler),
          ),
        if (tiere.isEmpty)
          Padding(
            key: const Key('tier_leer'),
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const PixelSymbol('haustier', farbe: Neon.gelb, groesse: 64),
                const SizedBox(height: 16),
                Text(
                  context.t('Du hast noch kein Haustier.'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  context.t('tier_adoptieren_hilfe'),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else ...[
          ListTile(
            dense: true,
            title: Text(
              max > 0
                  ? '${tiere.length} / $max ${context.t('Tiere')}'
                  : '${tiere.length} ${context.t('Tiere')}',
            ),
            subtitle: vorrat.isEmpty
                ? null
                : Text(
                    '${context.t('Vorrat')}: '
                    '${Zustand.zahl(vorrat['tierfutter'])} × ${_futterName(context, 'tierfutter')} · '
                    '${Zustand.zahl(vorrat['leckerli'])} × ${_futterName(context, 'leckerli')}',
                    key: const Key('tier_vorrat'),
                  ),
          ),
          for (final t in tiere) _karte(context, t, vorrat),
        ],
      ],
    );
  }

  Widget _karte(
    BuildContext context,
    Map<String, dynamic> t,
    Map<String, dynamic> vorrat,
  ) {
    final jetzt = context.nivos.jetzt();
    final (launeText, farbe) =
        _launen['${t['laune']}'] ?? ('${t['laune'] ?? ''}', Neon.textMatt);
    final aktionen = [for (final a in t['aktionen'] as List? ?? const []) '$a'];
    final futter = [for (final f in t['futter'] as List? ?? const []) '$f'];
    final dabei = t['aufenthalt'] == 'dabei';
    final zuHause = t['wohnt_in_wohnung'] == false
        ? context.t('im Hof')
        : context.t('daheim');
    final ort = dabei
        ? [
            context.t('dabei'),
            if (_mitnahme[t['mitnahme']] != null)
              context.t(_mitnahme[t['mitnahme']]!),
          ].join(' · ')
        : zuHause;
    final fell = '${t['fell'] ?? ''}';
    return Card(
      key: Key('tier_${t['id']}'),
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PixelSymbol(
                  'tier_${t['art']}',
                  farbe: farbe,
                  groesse: 40,
                  ersatz: Icons.pets,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t['name']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        [
                          '${t['art_name'] ?? t['art']}',
                          if (fell.isNotEmpty) fell,
                          ort,
                        ].join(' · '),
                        key: Key('tier_ort_${t['id']}'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (launeText.isNotEmpty)
                  Chip(
                    key: Key('tier_laune_${t['id']}'),
                    label: Text(context.t(launeText)),
                    side: BorderSide(color: farbe),
                    labelStyle: TextStyle(color: farbe),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            _balken(
              context,
              'tier_hunger_${t['id']}',
              context.t('Hunger'),
              tierWert(t, 'hunger', jetzt),
              Neon.gelb,
            ),
            const SizedBox(height: 6),
            _balken(
              context,
              'tier_zuneigung_${t['id']}',
              context.t('Zuneigung'),
              tierWert(t, 'zuneigung', jetzt),
              Neon.pink,
            ),
            if (aktionen.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (aktionen.contains('fuettern'))
                    PopupMenuButton<String>(
                      key: Key('tier_fuettern_${t['id']}'),
                      tooltip: context.t('Füttern'),
                      onSelected: (f) => _aendern(t, 'fuettern', f),
                      itemBuilder: (c) => [
                        for (final f in futter)
                          PopupMenuItem(
                            key: Key('futter_$f'),
                            value: f,
                            child: Text(
                              '${_futterName(context, f)} '
                              '(${Zustand.zahl(vorrat[f])})',
                            ),
                          ),
                      ],
                      child: Chip(
                        avatar: const Icon(Icons.restaurant, size: 18),
                        label: Text(context.t('Füttern')),
                      ),
                    ),
                  if (aktionen.contains('aufenthalt'))
                    ActionChip(
                      key: Key('tier_aufenthalt_${t['id']}'),
                      avatar: Icon(
                        dabei ? Icons.home : Icons.directions_walk,
                        size: 18,
                      ),
                      label: Text(
                        dabei
                            ? context.t('Nach Hause')
                            : context.t('Mitnehmen'),
                      ),
                      onPressed: () =>
                          _aendern(t, 'aufenthalt', dabei ? 'daheim' : 'dabei'),
                    ),
                  if (aktionen.contains('umbenennen'))
                    ActionChip(
                      key: Key('tier_umbenennen_${t['id']}'),
                      avatar: const Icon(Icons.edit, size: 18),
                      label: Text(context.t('Umbenennen')),
                      onPressed: () => _umbenennen(t),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _balken(
    BuildContext context,
    String key,
    String name,
    double wert,
    Color farbe,
  ) => Row(
    children: [
      SizedBox(width: 90, child: Text(name)),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            key: Key(key),
            value: wert / 100,
            minHeight: 8,
            color: farbe,
            backgroundColor: farbe.withValues(alpha: 0.15),
          ),
        ),
      ),
      SizedBox(
        width: 40,
        child: Text(
          '${wert.round()}',
          key: Key('${key}_wert'),
          textAlign: TextAlign.end,
        ),
      ),
    ],
  );

  Future<void> _umbenennen(Map<String, dynamic> t) async {
    final name = await showDialog<String>(
      context: context,
      builder: (c) => _NamenDialog(alt: '${t['name']}'),
    );
    final neu = name?.trim() ?? '';
    if (!mounted || neu.isEmpty || neu == t['name']) return;
    _aendern(t, 'umbenennen', neu);
  }
}

/// Asks for a new name; owns its text field.
class _NamenDialog extends StatefulWidget {
  const _NamenDialog({required this.alt});
  final String alt;

  @override
  State<_NamenDialog> createState() => _NamenDialogState();
}

class _NamenDialogState extends State<_NamenDialog> {
  late final _feld = TextEditingController(text: widget.alt);

  @override
  void dispose() {
    _feld.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t('Umbenennen')),
    content: TextField(
      key: const Key('tier_name'),
      controller: _feld,
      autofocus: true,
      maxLength: 16,
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('Abbrechen')),
      ),
      FilledButton(
        key: const Key('tier_name_ok'),
        onPressed: () => Navigator.pop(context, _feld.text),
        child: Text(context.t('OK')),
      ),
    ],
  );
}
