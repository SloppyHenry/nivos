import 'package:flutter/material.dart';

import '../os/register.dart';
import '../scanner_ansicht.dart';
import '../os/symbole.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

const osVersion = 'NivOS 2.0';

/// A page of the settings: title, glyph colour and icon.
typedef _Seite = (String titel, Color farbe, IconData symbol);

const _seiten = <String, _Seite>{
  'darstellung': ('Darstellung', Neon.violett, Icons.palette),
  'start': ('Startbildschirm', Neon.cyan, Icons.dashboard),
  'region': ('Sprache und Region', Neon.gelb, Icons.language),
  'mitteilungen': ('Mitteilungen', Neon.pink, Icons.notifications),
  'datenschutz': ('Datenschutz', Neon.gruen, Icons.shield),
  'apps': ('Apps', Neon.cyan, Icons.apps),
  'konto': ('Konto', Neon.violett, Icons.person),
  'info': ('Info', Neon.textMatt, Icons.info_outline),
};

const _gruppen = [
  ['darstellung', 'start', 'region'],
  ['mitteilungen', 'datenschutz'],
  ['apps'],
  ['konto', 'info'],
];

/// Everything in the server's `handy` section, plus what only concerns this device,
/// as an overview with sub-pages. A page `app:<id>` shows one installed app.
class EinstellungenApp extends StatefulWidget {
  const EinstellungenApp({super.key});

  @override
  State<EinstellungenApp> createState() => _EinstellungenState();
}

class _EinstellungenState extends State<EinstellungenApp> {
  final _pfad = <String>[];

  void _gehe(String seite) => setState(() => _pfad.add(seite));
  void _zurueck() => setState(_pfad.removeLast);

  @override
  Widget build(BuildContext context) {
    final seite = _pfad.lastOrNull;
    final Widget inhalt;
    if (seite == null) {
      inhalt = _Uebersicht(gehe: _gehe);
    } else {
      final app = seite.startsWith('app:') ? seite.substring(4) : null;
      final titel = app != null
          ? context.t(apps[app]?.name ?? app)
          : context.t(_seiten[seite]!.$1);
      inhalt = Column(
        children: [
          _Unterkopf(titel: titel, zurueck: _zurueck),
          Expanded(
            child: app != null
                ? _AppSeite(id: app, weg: _zurueck)
                : _Unterseite(seite: seite, gehe: _gehe),
          ),
        ],
      );
    }
    return PopScope(
      canPop: _pfad.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _pfad.isNotEmpty) _zurueck();
      },
      child: KeyedSubtree(key: ValueKey(seite), child: inhalt),
    );
  }
}

class _Unterkopf extends StatelessWidget {
  const _Unterkopf({required this.titel, required this.zurueck});
  final String titel;
  final VoidCallback zurueck;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return InkWell(
      key: const Key('einstellungen_zurueck'),
      onTap: zurueck,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 16, 6),
        child: Row(
          children: [
            Icon(Icons.chevron_left, color: c, shadows: textLeuchten(c)),
            const SizedBox(width: 4),
            Expanded(child: Text(titel, style: pixelStil(c, groesse: 13))),
          ],
        ),
      ),
    );
  }
}

/// A rounded glass group of rows, like the sections of a phone's settings.
class _Gruppe extends StatelessWidget {
  const _Gruppe(this.kinder, {this.titel});
  final List<Widget> kinder;
  final String? titel;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (titel != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
              child: Text(context.t(titel!), style: pixelStil(c, groesse: 10)),
            ),
          Container(
            decoration: glas(context, c, radius: 14, staerke: 0.3),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final (i, k) in kinder.indexed) ...[
                    if (i > 0) const Divider(height: 1, indent: 56),
                    k,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The small rounded square in front of a settings row.
Widget _zeichen(Color c, IconData symbol) => Container(
  width: 30,
  height: 30,
  decoration: ShapeDecoration(
    color: c.withValues(alpha: 0.22),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(color: c),
    ),
    shadows: leuchten(c, 0.4),
  ),
  child: Icon(symbol, size: 18, color: c),
);

class _Uebersicht extends StatelessWidget {
  const _Uebersicht({required this.gehe});
  final void Function(String) gehe;

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final c = Theme.of(context).colorScheme.primary;
    return ListView(
      key: const Key('einstellungen'),
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        if (z.fehler.isNotEmpty) ListTile(title: Text(z.fehler)),
        _Gruppe([
          ListTile(
            key: const Key('seite_konto_kopf'),
            leading: Kachel(id: 'kontakte', farbe: c, groesse: 44),
            title: Text(
              z.name,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              '${n.sitzung?.name ?? ''} · ${n.sitzung?.serverName ?? ''}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => gehe('konto'),
          ),
        ]),
        for (final g in _gruppen)
          _Gruppe([
            for (final id in g)
              ListTile(
                key: Key('seite_$id'),
                leading: _zeichen(_seiten[id]!.$2, _seiten[id]!.$3),
                title: Text(context.t(_seiten[id]!.$1)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (id == 'apps') Text('${z.installiert.length}'),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => gehe(id),
              ),
          ]),
      ],
    );
  }
}

class _Unterseite extends StatelessWidget {
  const _Unterseite({required this.seite, required this.gehe});
  final String seite;
  final void Function(String) gehe;

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final h = z.handy;
    final privat = h['datenschutz'] is Map ? h['datenschutz'] as Map : {};
    final ruhe = h['ruhezeiten'] is Map ? h['ruhezeiten'] as Map : {};
    final je = h['benachrichtigungen'] is Map
        ? (h['benachrichtigungen'] as Map).cast<String, dynamic>()
        : <String, dynamic>{};

    Widget wahl(String key, String text, Map<String, String> werte) => ListTile(
      title: Text(context.t(text)),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final e in werte.entries)
              ChoiceChip(
                key: Key('${key}_${e.key}'),
                label: Text(e.value),
                selected: h[key] == e.key,
                onSelected: (_) => n.einstellen(key, e.key),
              ),
          ],
        ),
      ),
    );

    Widget zeit(String key, String text) => ListTile(
      title: Text(context.t(text)),
      trailing: Text(
        context.uhrzeit((ruhe[key] as num? ?? 0).toInt()),
        style: const TextStyle(fontFamily: Schrift.mono),
      ),
      onTap: () async {
        final m = (ruhe[key] as num? ?? 0).toInt();
        final neu = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
        );
        if (neu != null) {
          n.einstellen('ruhezeiten', {key: neu.hour * 60 + neu.minute});
        }
      },
    );

    final gruppen = switch (seite) {
      'darstellung' => [
        _Gruppe([
          wahl('hintergrund', 'Hintergrund', {
            for (final id in hintergruende) id: context.t('bild_$id'),
          }),
          wahl('modus', 'Hell/dunkel', {
            'hell': context.t('Hell'),
            'dunkel': context.t('Dunkel'),
            'system': 'Auto',
          }),
          ListTile(
            title: Text(context.t('Akzentfarbe')),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 10,
                children: [
                  for (final a in akzente)
                    GestureDetector(
                      key: Key('akzent_$a'),
                      onTap: () => n.einstellen('akzent', a),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: ShapeDecoration(
                          color: farbe(a),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                          shadows: leuchten(
                            farbe(a),
                            h['akzent'] == a ? 1 : 0.3,
                          ),
                        ),
                        child: h['akzent'] == a
                            ? const Icon(
                                Icons.check,
                                size: 18,
                                color: Neon.nacht,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
          wahl('schrift', 'Schriftgröße', {
            'klein': 'A−',
            'normal': 'A',
            'gross': 'A+',
          }),
        ]),
      ],
      'start' => [
        _Gruppe([
          ListTile(
            leading: const Icon(Icons.pan_tool_alt),
            title: Text(context.t('Symbole verschieben')),
            subtitle: Text(context.t('start_hilfe')),
          ),
          ListTile(
            key: const Key('anordnung_zuruecksetzen'),
            leading: const Icon(Icons.restart_alt),
            title: Text(context.t('Startbildschirm zurücksetzen')),
            onTap: () => n.einstellen('anordnung', const <String>[]),
          ),
        ]),
      ],
      'region' => [
        _Gruppe([
          wahl('sprache', 'Sprache', {'de': 'Deutsch', 'en': 'English'}),
          wahl('zeitformat', 'Zeitformat', {'24h': '24 h', '12h': '12 h'}),
          wahl('einheiten', 'Einheiten', {'metrisch': 'km', 'imperial': 'mi'}),
        ]),
      ],
      'mitteilungen' => [
        _Gruppe([
          SwitchListTile(
            key: const Key('ruhe_an'),
            title: Text(context.t('Ruhezeiten')),
            value: ruhe['an'] == true,
            onChanged: (an) => n.einstellen('ruhezeiten', {'an': an}),
          ),
          if (ruhe['an'] == true) ...[zeit('von', 'Von'), zeit('bis', 'Bis')],
        ]),
        _Gruppe(titel: 'Apps', [
          for (final id in z.installiert.where(apps.containsKey))
            SwitchListTile(
              key: Key('melden_$id'),
              secondary: Kachel(
                id: id,
                farbe: apps[id]!.farbton,
                groesse: 30,
                ersatz: apps[id]!.symbol,
              ),
              title: Text(context.t(apps[id]!.name)),
              value: je[id] != false,
              // The server replaces the whole map.
              onChanged: (an) =>
                  n.einstellen('benachrichtigungen', {...je, id: an}),
            ),
        ]),
      ],
      'datenschutz' => [
        _Gruppe([
          SwitchListTile(
            key: const Key('online_sichtbar'),
            title: Text(context.t('Online sichtbar')),
            value: privat['online_sichtbar'] != false,
            onChanged: (an) =>
                n.einstellen('datenschutz', {'online_sichtbar': an}),
          ),
          SwitchListTile(
            title: Text(context.t('Ruf sichtbar')),
            value: privat['ruf_sichtbar'] == true,
            onChanged: (an) =>
                n.einstellen('datenschutz', {'ruf_sichtbar': an}),
          ),
        ]),
      ],
      'apps' => [
        _Gruppe(titel: 'Installiert', [
          for (final id in z.installiert)
            ListTile(
              key: Key('app_seite_$id'),
              leading: Kachel(
                id: id,
                farbe: apps[id]?.farbton ?? Neon.violett,
                groesse: 34,
                ersatz: apps[id]?.symbol,
              ),
              title: Text(context.t(apps[id]?.name ?? id)),
              subtitle: Text(
                context.t(_istSystem(context, id) ? 'System' : 'App'),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => gehe('app:$id'),
            ),
        ]),
      ],
      'konto' => [
        _Gruppe([
          ListTile(title: Text(z.name), subtitle: Text(n.sitzung?.name ?? '')),
          SwitchListTile(
            key: const Key('sperrbildschirm'),
            title: Text(context.t('Sperrbildschirm (dieses Gerät)')),
            value: n.sperrbildschirm,
            onChanged: n.sperrbildschirmSetzen,
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
          child: OutlinedButton.icon(
            key: const Key('koppeln'),
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () async {
              final link = await ScannerAnsicht.oeffnen(context);
              if (link != null) await n.koppeln(link);
            },
            label: Text(context.t('Mit Spiel am Computer koppeln')),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: FilledButton(
            key: const Key('abmelden'),
            style: FilledButton.styleFrom(backgroundColor: Neon.pink),
            onPressed: () => n.abmelden(),
            child: Text(context.t('Abmelden')),
          ),
        ),
      ],
      _ => [
        _Gruppe([
          ListTile(
            title: const Text('Version'),
            trailing: const Text(osVersion),
          ),
          ListTile(
            title: const Text('Server'),
            trailing: Text(n.sitzung?.serverName ?? ''),
          ),
          ListTile(title: Text(context.t('Gerät')), subtitle: Text(z.geraet)),
        ]),
      ],
    };
    return ListView(
      key: Key('einstellungen_$seite'),
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        if (z.fehler.isNotEmpty) ListTile(title: Text(z.fehler)),
        ...gruppen,
      ],
    );
  }
}

bool _istSystem(BuildContext context, String id) =>
    context.zustand.angebot.any((a) => a['id'] == id && a['system'] == true);

/// One installed app: what it is, its notifications, and uninstalling.
class _AppSeite extends StatelessWidget {
  const _AppSeite({required this.id, required this.weg});
  final String id;
  final VoidCallback weg;

  Future<void> _deinstallieren(BuildContext context) async {
    final n = context.nivos;
    final name = context.t(apps[id]?.name ?? id);
    final ja = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$name ${context.t('deinstallieren?')}'),
        content: Text(context.t('deinstallieren_hilfe')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(context.t('Abbrechen')),
          ),
          FilledButton(
            key: const Key('deinstallieren_ja'),
            style: FilledButton.styleFrom(backgroundColor: Neon.pink),
            onPressed: () => Navigator.pop(c, true),
            child: Text(context.t('Deinstallieren')),
          ),
        ],
      ),
    );
    if (ja != true) return;
    n.anfragen('app_aendern', {'app': id, 'installieren': 0});
    weg();
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final app = apps[id];
    final c = app?.farbton ?? Neon.violett;
    final system = _istSystem(context, id);
    final je = z.handy['benachrichtigungen'] is Map
        ? (z.handy['benachrichtigungen'] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    final angebot = z.angebot.where((a) => a['id'] == id).firstOrNull;
    final preis = (angebot?['preis'] as num?)?.toInt() ?? 0;
    return ListView(
      key: Key('app_einstellungen_$id'),
      children: [
        const SizedBox(height: 12),
        Center(
          child: Kachel(id: id, farbe: c, groesse: 76, ersatz: app?.symbol),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            context.t(app?.name ?? id),
            style: pixelStil(c, groesse: 16),
          ),
        ),
        const SizedBox(height: 8),
        _Gruppe([
          ListTile(
            title: Text(context.t('Art')),
            trailing: Text(context.t(system ? 'System' : 'App')),
          ),
          if (!system)
            ListTile(
              title: Text(context.t('Preis')),
              trailing: Text(
                preis == 0
                    ? context.t('Kostenlos')
                    : '${context.geld(preis)}${z.gekauft(id) ? ' · ${context.t('Gekauft')}' : ''}',
              ),
            ),
          SwitchListTile(
            key: Key('app_melden_$id'),
            title: Text(context.t('Mitteilungen')),
            value: je[id] != false,
            onChanged: (an) =>
                n.einstellen('benachrichtigungen', {...je, id: an}),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.all(14),
          child: system
              ? Text(
                  context.t('system_hilfe'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                )
              : OutlinedButton.icon(
                  key: const Key('deinstallieren'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Neon.pink,
                    side: const BorderSide(color: Neon.pink),
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: () => _deinstallieren(context),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(context.t('Deinstallieren')),
                ),
        ),
      ],
    );
  }
}
