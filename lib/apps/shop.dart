import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';
import 'moebel_bild.dart';

/// "Nivo Shop": the furniture catalog of the online way with search and kinds, pictures and
/// prices; buying delivers into the furniture storage ("Mein Lager"), where pieces can be
/// sold again. Cash and every purchase are checked by the server.
class ShopApp extends StatefulWidget {
  const ShopApp({super.key});

  @override
  State<ShopApp> createState() => _ShopState();
}

class _ShopState extends State<ShopApp> {
  String _suche = '';
  String _art = '';
  bool _lager = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.nivos.anfragen('moebel_katalog_holen');
    });
  }

  @override
  Widget build(BuildContext context) {
    final z = context.zustand;
    final k = z.einrichtung.katalog;
    if (k.isEmpty) {
      return Center(
        child: Text(
          z.fehler.isNotEmpty ? z.fehler : context.t('Lade Katalog …'),
        ),
      );
    }
    return Column(
      children: [
        if (z.fehler.isNotEmpty)
          ListTile(
            dense: true,
            leading: const Icon(Icons.info_outline, color: Neon.pink),
            title: Text(z.fehler),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                label: Text(context.t('Katalog')),
                icon: const Icon(Icons.storefront),
              ),
              ButtonSegment(
                value: true,
                label: Text(
                  '${context.t('Mein Lager')} (${_stueck(z.einrichtung.lager)})',
                ),
                icon: const Icon(Icons.inventory_2),
              ),
            ],
            selected: {_lager},
            onSelectionChanged: (s) => setState(() => _lager = s.first),
          ),
        ),
        Expanded(child: _lager ? _lagerListe(context) : _katalog(context, k)),
      ],
    );
  }

  static int _stueck(List<Map<String, dynamic>> l) =>
      l.fold(0, (n, p) => n + Zustand.zahl(p['anzahl']));

  Widget _katalog(BuildContext context, Map<String, dynamic> k) {
    final alle = Zustand.liste(k['angebote']);
    final arten = <String>{for (final a in alle) moebelArt(a)}.toList()..sort();
    final such = _suche.toLowerCase();
    final liste = alle
        .where((a) => _art.isEmpty || moebelArt(a) == _art)
        .where(
          (a) => such.isEmpty || '${a['name']}'.toLowerCase().contains(such),
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            key: const Key('shop_suche'),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.t('Suchen …'),
              isDense: true,
            ),
            onChanged: (t) => setState(() => _suche = t),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            children: [
              for (final a in ['', ...arten])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ChoiceChip(
                    key: Key('shop_art_${a.isEmpty ? 'alle' : a}'),
                    label: Text(a.isEmpty ? context.t('Alle') : context.t(a)),
                    selected: _art == a,
                    onSelected: (_) => setState(() => _art = a),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(10),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 130,
              mainAxisExtent: 150,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: liste.length,
            itemBuilder: (_, i) => _Karte(
              angebot: liste[i],
              bestand: context.zustand.einrichtung.bestand(
                '${liste[i]['teil']}',
              ),
              tippen: () => _kaufen(context, liste[i]),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _kaufen(BuildContext context, Map<String, dynamic> a) async {
    final max = Zustand.zahl(context.zustand.einrichtung.katalog['max_menge']);
    final menge = await showModalBottomSheet<int>(
      context: context,
      builder: (_) => Umgebung(
        nivos: context.nivos,
        mimik: Umgebung.von(context).mimik,
        child: KaufBlatt(angebot: a, maxMenge: max < 1 ? 1 : max),
      ),
    );
    if (menge == null || !context.mounted) return;
    context.nivos.anfragen('wohnung_aendern', {
      'aktion': {'art': 'kaufen', 'teil': a['teil'], 'menge': menge},
    });
  }

  Widget _lagerListe(BuildContext context) {
    final l = context.zustand.einrichtung.lager;
    if (l.isEmpty) {
      return Center(
        child: Text(
          context.t('Dein Möbellager ist leer.'),
          key: const Key('lager_leer'),
        ),
      );
    }
    return ListView(
      children: [
        for (final p in l)
          ListTile(
            key: Key('lager_${p['teil']}_${p['farbe']}'),
            leading: MoebelBild('${p['teil']}', groesse: 44),
            title: Text('${p['name'] ?? p['teil']}'),
            subtitle: Text(
              '×${Zustand.zahl(p['anzahl'])} · ${context.t('Verkauf')}: '
              '${context.geld(Zustand.zahl(p['erloes']))}',
            ),
            trailing: FilledButton.tonal(
              key: Key('lager_verkaufen_${p['teil']}'),
              onPressed: () => context.nivos.anfragen('wohnung_aendern', {
                'aktion': {
                  'art': 'lager_verkaufen',
                  'teil': p['teil'],
                  'farbe': p['farbe'],
                  'menge': 1,
                },
              }),
              child: Text(context.t('Verkaufen')),
            ),
          ),
      ],
    );
  }
}

class _Karte extends StatelessWidget {
  const _Karte({
    required this.angebot,
    required this.bestand,
    required this.tippen,
  });

  final Map<String, dynamic> angebot;
  final int bestand;
  final VoidCallback tippen;

  @override
  Widget build(BuildContext context) {
    final selten = angebot['selten'] == true;
    return InkWell(
      key: Key('shop_${angebot['teil']}'),
      borderRadius: BorderRadius.circular(10),
      onTap: tippen,
      child: Ink(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Neon.nacht.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selten ? Neon.gelb : Neon.dunst),
        ),
        child: Column(
          children: [
            MoebelBild('${angebot['teil']}', groesse: 72),
            const SizedBox(height: 4),
            Text(
              '${angebot['name']}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11),
            ),
            const Spacer(),
            Text(
              bestand > 0
                  ? '${context.geld(Zustand.zahl(angebot['preis']))} · ×$bestand'
                  : '${context.geld(Zustand.zahl(angebot['preis']))}',
              style: TextStyle(
                fontFamily: Schrift.mono,
                fontSize: 11,
                color: selten ? Neon.gelb : Neon.cyan,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Details of one offer with amount and "Kaufen"; pops the amount. Too little cash keeps
/// the button off (the server checks again).
class KaufBlatt extends StatefulWidget {
  const KaufBlatt({super.key, required this.angebot, required this.maxMenge});

  final Map<String, dynamic> angebot;
  final int maxMenge;

  @override
  State<KaufBlatt> createState() => _KaufBlattState();
}

class _KaufBlattState extends State<KaufBlatt> {
  int _menge = 1;

  @override
  Widget build(BuildContext context) {
    final a = widget.angebot;
    final preis = Zustand.zahl(a['preis']);
    final bar = context.zustand.bar;
    final summe = preis * _menge;
    final reicht = summe <= bar;
    String m(Object? v) =>
        (v as num? ?? 0).toStringAsFixed(2).replaceAll('.', ',');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                MoebelBild('${a['teil']}', groesse: 84, rand: Neon.cyan),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${a['name']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '${context.t(moebelArt(a))} · ${m(a['breite'])} × ${m(a['tiefe'])} × ${m(a['hoehe'])} m',
                      ),
                      if (a['selten'] == true)
                        Text(
                          context.t('Seltenes Stück'),
                          style: const TextStyle(color: Neon.gelb),
                        ),
                      Text(
                        '${context.t('Im Lager')}: ${context.zustand.einrichtung.bestand('${a['teil']}')}',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                IconButton(
                  key: const Key('menge_weniger'),
                  onPressed: _menge > 1 ? () => setState(() => _menge--) : null,
                  icon: const Icon(Icons.remove),
                ),
                Text('$_menge', key: const Key('menge')),
                IconButton(
                  key: const Key('menge_mehr'),
                  onPressed: _menge < widget.maxMenge
                      ? () => setState(() => _menge++)
                      : null,
                  icon: const Icon(Icons.add),
                ),
                const Spacer(),
                Text(
                  '${context.geld(summe)}',
                  style: const TextStyle(fontFamily: Schrift.mono),
                ),
              ],
            ),
            if (!reicht)
              Text(
                context.t('Dafür reicht dein Bargeld nicht'),
                key: const Key('zu_wenig'),
                style: const TextStyle(color: Neon.pink),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const Key('kaufen'),
              onPressed: reicht ? () => Navigator.pop(context, _menge) : null,
              icon: const Icon(Icons.shopping_cart),
              label: Text(
                '${context.t('Kaufen')} · ${context.t('Lieferung ins Lager')}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
