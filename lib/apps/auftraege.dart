import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Kinds of orders: id → (name, icon, colour).
const auftragArten = <String, (String, IconData, Color)>{
  'bauen': ('Bauen', Icons.construction, Neon.gelb),
  'besorgen': ('Besorgen', Icons.inventory_2, Neon.cyan),
  'liefern': ('Liefern', Icons.local_shipping, Neon.gruen),
  'sonstiges': ('Offener Spielauftrag', Icons.edit_note, Neon.violett),
};

/// The order market: take open orders, follow your own, post new ones. The server holds the
/// pay in escrow and decides everything; this only shows and asks.
class AuftraegeApp extends StatefulWidget {
  const AuftraegeApp({super.key});

  @override
  State<AuftraegeApp> createState() => _AuftraegeState();
}

class _AuftraegeState extends State<AuftraegeApp> {
  int _reiter = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.nivos.anfragen('markt_holen');
    });
  }

  @override
  Widget build(BuildContext context) {
    final z = context.zustand;
    final ich = z.ich;
    final offen = z.markt
        .where((a) => a['status'] == 'offen' && a['von'] != ich)
        .toList();
    final meine = z.markt.where((a) => a['von'] == ich).toList();
    final angenommen = z.markt.where((a) => a['nehmer'] == ich).toList();
    final listen = [offen, angenommen, meine];
    final leer = [
      'Keine offenen Aufträge',
      'Du hast nichts angenommen',
      'Du hast nichts eingestellt',
    ];
    final c = Theme.of(context).colorScheme.primary;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('auftrag_neu'),
        backgroundColor: Neon.gelb,
        foregroundColor: Neon.nacht,
        onPressed: () => _neu(context),
        icon: const Icon(Icons.add),
        label: Text(context.t('Auftrag einstellen')),
      ),
      body: Column(
        children: [
          if (z.fehler.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                z.fehler,
                key: const Key('markt_fehler'),
                style: const TextStyle(color: Neon.pink),
              ),
            ),
          if (z.buchungen.isNotEmpty) _Buchung(z.buchungen.first),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (final (i, t) in ['Offen', 'Angenommen', 'Meine'].indexed)
                  ButtonSegment(
                    value: i,
                    label: FittedBox(
                      child: Text(
                        '${context.t(t)} ${listen[i].length}',
                        key: Key('reiter_$i'),
                        maxLines: 1,
                      ),
                    ),
                  ),
              ],
              selected: {_reiter},
              onSelectionChanged: (s) => setState(() => _reiter = s.first),
            ),
          ),
          Expanded(
            child: listen[_reiter].isEmpty
                ? Center(
                    child: Text(
                      context.t(leer[_reiter]),
                      style: pixelStil(c, groesse: 10),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                    children: [for (final a in listen[_reiter]) _Karte(a)],
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _neu(BuildContext context) async {
    final felder = await showModalBottomSheet<Map<String, Object>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _Formular(),
    );
    if (felder != null && context.mounted) {
      context.nivos.anfragen('auftrag_einstellen', felder);
      setState(() => _reiter = 2);
    }
  }
}

/// One order with what the player may do with it.
class _Karte extends StatelessWidget {
  const _Karte(this.a);
  final Map<String, dynamic> a;

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final ich = n.zustand.ich;
    final art = auftragArten[a['art']] ?? auftragArten['sonstiges']!;
    final id = '${a['id']}';
    final status = '${a['status']}';
    final bis = DateTime.fromMillisecondsSinceEpoch(
      Zustand.zahl(a['bis']) * 1000,
    );
    final rest = bis.difference(n.jetzt());
    void tun(String aktion) =>
        n.anfragen('auftrag_aendern', {'auftrag': id, 'aktion': aktion});
    Widget knopf(String aktion, String text, {bool haupt = false}) => Padding(
      padding: const EdgeInsets.only(left: 8),
      child: haupt
          ? FilledButton(
              key: Key('${aktion}_$id'),
              onPressed: () => tun(aktion),
              child: Text(context.t(text)),
            )
          : OutlinedButton(
              key: Key('${aktion}_$id'),
              onPressed: () => tun(aktion),
              child: Text(context.t(text)),
            ),
    );
    final knoepfe = <Widget>[
      if (status == 'offen' && a['von'] != ich)
        knopf('annehmen', 'Annehmen', haupt: true),
      if (a['nehmer'] == ich && status == 'angenommen') ...[
        knopf('zurueckgeben', 'Zurückgeben'),
        knopf('melden', 'Erledigt melden', haupt: true),
      ],
      if (a['von'] == ich && status == 'gemeldet') ...[
        knopf('ablehnen', 'Noch nicht fertig'),
        knopf('bestaetigen', 'Bestätigen', haupt: true),
      ],
      if (a['von'] == ich &&
          (status == 'offen' || status == 'angenommen' && rest.isNegative))
        knopf('zurueckziehen', 'Zurückziehen'),
    ];
    return Container(
      key: Key('auftrag_$id'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: glas(context, art.$3, staerke: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(art.$2, color: art.$3, shadows: textLeuchten(art.$3, 0.6)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${a['titel']}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 16,
                  ),
                ),
              ),
              Text(
                context.geld(Zustand.zahl(a['lohn'])),
                style: TextStyle(
                  fontFamily: Schrift.mono,
                  fontSize: 16,
                  color: Neon.gruen,
                  shadows: textLeuchten(Neon.gruen, 0.4),
                ),
              ),
            ],
          ),
          if ('${a['text'] ?? ''}'.isNotEmpty && a['text'] != a['titel'])
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('${a['text']}'),
            ),
          const SizedBox(height: 6),
          Text(
            [
              '${context.t('von')} ${a['von_name'] ?? a['von']}',
              if (a['nehmer'] != null)
                '${context.t('für')} ${a['nehmer_name'] ?? a['nehmer']}',
              context.t('status_$status'),
              if (a['von'] != ich)
                '${context.t('Auszahlung')} ${context.geld(Zustand.nachGebuehr(Zustand.zahl(a['lohn'])))}',
              if (!rest.isNegative) '${context.t('noch')} ${_dauer(rest)}',
            ].join(' · '),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (knoepfe.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  runSpacing: 6,
                  children: knoepfe,
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _dauer(Duration d) => d.inDays > 0
      ? '${d.inDays} d ${d.inHours % 24} h'
      : '${d.inHours} h ${d.inMinutes % 60} min';
}

/// The latest money booking of the market, with the fee it cost.
class _Buchung extends StatelessWidget {
  const _Buchung(this.b);
  final Map<String, dynamic> b;

  @override
  Widget build(BuildContext context) {
    final betrag = Zustand.zahl(b['betrag']);
    final gebuehr = Zustand.zahl(b['gebuehr']);
    final art = switch (b['art']) {
      'treuhand' => 'Lohn zurückgelegt',
      'marktgebuehr' => 'Einstellgebühr',
      'auftrag_geteilt' => 'Geteilter Lohn',
      _ => 'Auszahlung',
    };
    final titel = '${b['titel'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Text(
        [
          '${context.t(art)}${titel.isEmpty ? '' : ' „$titel“'}: '
              '${betrag > 0 ? '+' : ''}${context.geld(betrag)}',
          if (gebuehr > 0)
            '${context.geld(gebuehr)} ${context.t('Marktgebühr')}',
        ].join(' · '),
        key: const Key('markt_buchung'),
        style: TextStyle(color: betrag > 0 ? Neon.gruen : Neon.gelb),
      ),
    );
  }
}

class _Formular extends StatefulWidget {
  const _Formular();

  @override
  State<_Formular> createState() => _FormularState();
}

/// The list title: the first line, cut at a word to fit 60 characters.
String _kurz(String text) {
  final zeile = text.split('\n').first.trim();
  if (zeile.length <= 60) return zeile;
  final schnitt = zeile.substring(0, 59);
  final wort = schnitt.lastIndexOf(' ');
  return '${wort > 20 ? schnitt.substring(0, wort) : schnitt}…';
}

class _FormularState extends State<_Formular> {
  final _titel = TextEditingController();
  final _lohn = TextEditingController(text: '50');
  double _tage = 3;

  @override
  void dispose() {
    _titel.dispose();
    _lohn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final z = context.zustand;
    final lohn = int.tryParse(_lohn.text) ?? 0;
    const gebuehr = Zustand.einstellGebuehr;
    final ok =
        _titel.text.trim().isNotEmpty && lohn >= 1 && lohn + gebuehr <= z.bar;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('Offener Spielauftrag'),
              style: pixelStil(Neon.gelb, groesse: 14),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('auftrag_titel'),
              controller: _titel,
              maxLength: 300,
              maxLines: 4,
              minLines: 2,
              decoration: InputDecoration(
                labelText: context.t('Was möchtest du?'),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('auftrag_lohn'),
              controller: _lohn,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: context.t('Lohn in Gelt'),
                helperText:
                    '${context.t('Wird sofort aus deinem Bargeld treuhänderisch zurückgelegt')} (${context.geld(z.bar)})',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Text(
              [
                '${context.t('Kosten')}: ${context.geld(lohn + gebuehr)} '
                    '(${context.geld(lohn)} ${context.t('Lohn')} + ${context.geld(gebuehr)} ${context.t('Einstellgebühr, nicht erstattet')})',
                '${context.t('Auszahlung an den Auftragnehmer')}: ${context.geld(Zustand.nachGebuehr(lohn))} '
                    '(${Zustand.auszahlProzent} % ${context.t('Marktgebühr')})',
              ].join('\n'),
              key: const Key('auftrag_gebuehr'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              '${context.t('Laufzeit')}: ${_tage.round()} ${context.t('Tage')}',
            ),
            Slider(
              value: _tage,
              min: 1,
              max: 14,
              divisions: 13,
              onChanged: (v) => setState(() => _tage = v),
            ),
            FilledButton(
              key: const Key('auftrag_senden'),
              onPressed: ok
                  ? () => Navigator.pop(context, <String, Object>{
                      'titel': _kurz(_titel.text.trim()),
                      'text': _titel.text.trim(),
                      'art': 'sonstiges',
                      'lohn': lohn,
                      'tage': _tage.round(),
                    })
                  : null,
              child: Text(context.t('Einstellen')),
            ),
          ],
        ),
      ),
    );
  }
}
