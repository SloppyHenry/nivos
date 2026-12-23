import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';
import 'eauto.dart';

/// Kinds of shops (`laden_ort.art`): name and symbol.
const ladenArten = <String, (String, IconData)>{
  'ramen': ('Ramen-Bar', Icons.ramen_dining),
  'lebensmittel': ('Lebensmittel', Icons.local_grocery_store),
  'kleidung': ('Mode', Icons.checkroom),
  'schallplatten': ('Platten', Icons.album),
  'friseur': ('Friseur', Icons.content_cut),
  'tierbedarf': ('Tierbedarf', Icons.pets),
  'bar': ('Bar', Icons.sports_bar),
  'club': ('Club', Icons.nightlife),
  'tauchen': ('Tauchladen', Icons.scuba_diving),
  'automat': ('Automat', Icons.local_drink),
};

IconData ladenSymbol(Object? art) => ladenArten[art]?.$2 ?? Icons.storefront;

/// Opening hours of a shop or shop kind, e.g. "17:00–06:00"; null for always open.
String? oeffnungszeit(BuildContext context, Map<String, dynamic> l) {
  final auf = l['oeffnet'], zu = l['schliesst'];
  if (auf is! num || zu is! num) return null;
  if (auf == zu) return context.t('rund um die Uhr');
  return '${context.uhrzeit((auf * 60).round())}–${context.uhrzeit((zu * 60).round())}';
}

/// The shops and vending machines of the city, nearest first, filterable by kind. Tapping one
/// sets the Navi goal; the info button shows its goods and prices. Buying is in the game.
class LaedenAnsicht extends StatefulWidget {
  const LaedenAnsicht({super.key, required this.ziel});

  /// Sets the Navi goal to a shop.
  final void Function(Map<String, dynamic> laden) ziel;

  @override
  State<LaedenAnsicht> createState() => _LaedenState();
}

class _LaedenState extends State<LaedenAnsicht> {
  String? _art;
  Map<String, dynamic>? _detail;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.nivos.leiseAnfragen('laeden_holen');
    });
  }

  @override
  Widget build(BuildContext context) {
    final z = context.zustand;
    final d = _detail;
    if (d != null) return _sortiment(context, z, d);
    final hinweis = _hinweis(context, z);
    if (hinweis != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          hinweis,
          key: const Key('laeden_hinweis'),
          textAlign: TextAlign.center,
        ),
      );
    }
    final ort = z.ort;
    final alle = z.ladenOrte;
    final arten = [
      for (final a in ladenArten.keys)
        if (alle.any((l) => l['art'] == a)) a,
    ];
    final liste = [
      for (final l in alle)
        if (_art == null || l['art'] == _art) l,
    ];
    if (ort.isNotEmpty) {
      liste.sort((a, b) => abstandM(ort, a).compareTo(abstandM(ort, b)));
    } else {
      liste.sort((a, b) => '${a['name']}'.compareTo('${b['name']}'));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          title: Text(
            context.t('Läden'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subtitle: Text(context.t('Tippe einen Laden an, um hinzufahren.')),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              _filter(context, null, context.t('Alle'), Icons.storefront),
              for (final a in arten)
                _filter(
                  context,
                  a,
                  context.t(ladenArten[a]!.$1),
                  ladenSymbol(a),
                ),
            ],
          ),
        ),
        Flexible(
          child: ListView(
            key: const Key('laeden_liste'),
            shrinkWrap: true,
            children: [
              if (liste.isEmpty)
                ListTile(title: Text(context.t('Keine Läden gefunden.'))),
              for (final l in liste) _zeile(context, z, l),
            ],
          ),
        ),
      ],
    );
  }

  /// Text instead of the list: loading, refused by an older server, or closed by the admin.
  String? _hinweis(BuildContext context, Zustand z) {
    if (!z.laedenAn) {
      return context.t('Läden sind auf diesem Server geschlossen.');
    }
    if (z.laeden.isNotEmpty) return null;
    if (z.fehlerZu['laeden_holen'] != null) {
      return context.t('Dieser Server kennt keine Läden.');
    }
    return context.t('Lade Läden …');
  }

  Widget _filter(BuildContext context, String? art, String name, IconData s) =>
      Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          key: Key('laeden_filter_${art ?? 'alle'}'),
          avatar: Icon(s, size: 18),
          label: Text(name),
          selected: _art == art,
          onSelected: (_) => setState(() => _art = art),
        ),
      );

  Widget _zeile(BuildContext context, Zustand z, Map<String, dynamic> l) {
    final offen = l['offen'] == true;
    final zeit = oeffnungszeit(context, l);
    return ListTile(
      key: Key('laden_${l['id']}'),
      leading: Icon(
        ladenSymbol(l['art']),
        color: offen ? Neon.gelb : Neon.textMatt,
      ),
      title: Text('${l['name']}'),
      subtitle: Text(
        [
          context.t(offen ? 'geöffnet' : 'geschlossen'),
          ?zeit,
          if (z.ort.isNotEmpty) context.strecke(abstandM(z.ort, l)),
        ].join(' · '),
        style: TextStyle(color: offen ? Neon.gruen : null),
      ),
      trailing: IconButton(
        key: Key('laden_info_${l['id']}'),
        tooltip: context.t('Sortiment'),
        icon: const Icon(Icons.info_outline),
        onPressed: () => setState(() => _detail = l),
      ),
      onTap: () => widget.ziel(l),
    );
  }

  Widget _sortiment(BuildContext context, Zustand z, Map<String, dynamic> l) {
    final art = z.ladenArten.where((a) => a['id'] == l['art']).firstOrNull;
    final waren = Zustand.liste(art?['sortiment']);
    final zeit = oeffnungszeit(context, l) ?? oeffnungszeit(context, art ?? {});
    final prozent = Zustand.zahl(z.laeden['preis_prozent']);
    return Column(
      key: const Key('laden_detail'),
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: IconButton(
            key: const Key('laden_zurueck'),
            icon: const Icon(Icons.arrow_back),
            onPressed: () => setState(() => _detail = null),
          ),
          title: Text(
            '${l['name']}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subtitle: Text(
            [
              context.t(l['offen'] == true ? 'geöffnet' : 'geschlossen'),
              ?zeit,
              if (prozent > 0 && prozent != 100)
                '${context.t('Preise')} $prozent %',
            ].join(' · '),
          ),
          trailing: IconButton(
            key: const Key('laden_hin'),
            tooltip: context.t('Hinführen'),
            icon: const Icon(Icons.navigation),
            onPressed: () => widget.ziel(l),
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              if (waren.isEmpty)
                ListTile(title: Text(context.t('Kein Sortiment bekannt.'))),
              for (final w in waren)
                ListTile(
                  key: Key('ware_${w['id']}'),
                  dense: true,
                  leading: Icon(_warenSymbol(w['art']), size: 20),
                  title: Text('${w['name'] ?? w['id']}'),
                  subtitle: _warenInfo(context, z, w),
                  trailing: Text(
                    context.geld(Zustand.zahl(w['preis'])),
                    style: const TextStyle(
                      fontFamily: Schrift.mono,
                      color: Neon.gelb,
                    ),
                  ),
                ),
              ListTile(
                dense: true,
                title: Text(
                  context.t('Kaufen kannst du im Spiel an der Kasse.'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget? _warenInfo(BuildContext context, Zustand z, Map<String, dynamic> w) {
    final ab = Zustand.zahl(w['ansehen']);
    final teile = [
      if (z.sammlung.contains('${w['id']}'))
        context.t('schon in deiner Sammlung'),
      if (ab > 0) '${context.t('ab Ansehen')} $ab',
    ];
    return teile.isEmpty ? null : Text(teile.join(' · '));
  }

  static IconData _warenSymbol(Object? art) => switch (art) {
    'kleidung' => Icons.checkroom,
    'platte' => Icons.album,
    'friseur' => Icons.content_cut,
    'verzehr' => Icons.local_bar,
    _ => Icons.shopping_bag_outlined,
  };
}
