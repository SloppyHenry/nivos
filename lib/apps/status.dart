import 'dart:math';

import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Money, reputation, shift, property, carried items and the character's phone.
class StatusApp extends StatelessWidget {
  const StatusApp({super.key});

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final schicht = z.schicht(n.jetzt());
    final besitz = [
      ...Zustand.liste(z.leben['immobilien']),
      ...Zustand.liste(z.leben['fahrzeuge']),
    ];
    final inventar = Zustand.liste(z.leben['inventar']);
    final aktiv = z.handys
        .where((g) => g['id'] == z.leben['aktives_handy'])
        .firstOrNull;
    final huelle = Zustand.karte(aktiv?['huelle']);
    void geraet(String aktion, Object? id, [Object? h = '']) => n.anfragen(
      'geraet_aendern',
      {'aktion': aktion, 'geraet': id, 'huelle': h},
    );
    Widget karte(String titel, String text, String key, Color akzent) =>
        Container(
          margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          decoration: glas(context, akzent, radius: 12, staerke: 0.35),
          child: Material(
            type: MaterialType.transparency,
            child: ListTile(
              title: Text(
                context.t(titel),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: akzent,
                ),
              ),
              subtitle: Text(
                text,
                key: Key(key),
                style: const TextStyle(fontFamily: Schrift.mono, fontSize: 14),
              ),
            ),
          ),
        );
    return ListView(
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      children: [
        if (z.fehler.isNotEmpty) ListTile(title: Text(z.fehler)),
        karte(
          'Geld',
          '${context.geld(z.bar)} ${context.t('bar')} · ${context.geld(z.konto)} ${context.t('Konto_Geld')}',
          'geld',
          Neon.gelb,
        ),
        karte(
          'Ruf',
          '${context.t('Ansehen')} ${z.ansehen} · ${context.t('Straßenruf')} ${z.strassenruf}',
          'ruf',
          Neon.violett,
        ),
        karte(
          'Schicht',
          schicht == null
              ? context.t('Keine')
              : '${schicht.$1} ${context.t('noch')} ${schicht.$2 ~/ 60}:${(schicht.$2 % 60).toString().padLeft(2, '0')}',
          'schicht',
          Neon.cyan,
        ),
        ListTile(title: Text(context.t('Besitz'))),
        if (besitz.isEmpty)
          ListTile(dense: true, title: Text(context.t('Nichts'))),
        for (final b in besitz)
          ListTile(
            dense: true,
            title: Text('${b['typ']}'),
            // Distance from the middle of the map.
            subtitle: Text(
              context.strecke(
                sqrt(
                  pow((b['x'] as num? ?? 0).toDouble(), 2) +
                      pow((b['z'] as num? ?? 0).toDouble(), 2),
                ),
              ),
            ),
          ),
        ListTile(title: Text(context.t('Inventar'))),
        if (inventar.isEmpty)
          ListTile(
            key: const Key('inventar_leer'),
            dense: true,
            title: Text(context.t('Nichts')),
          ),
        for (final g in inventar)
          ListTile(
            key: Key('inventar_${g['id']}'),
            dense: true,
            leading: const Icon(Icons.backpack_outlined),
            // Unknown ids (newer game data) show the id instead of a name.
            title: Text('${g['name'] ?? g['id']}'),
            trailing: Text('× ${Zustand.zahl(g['anzahl'])}'),
          ),
        karte('Gerät', z.geraet, 'geraet', Neon.violett),
        for (final g in z.handys)
          ListTile(
            key: Key('handy_${g['id']}'),
            dense: true,
            leading: Icon(Icons.smartphone, color: farbe(g['farbe'])),
            title: Text(Zustand.modellName(g['modell'])),
            trailing: g['id'] == z.leben['aktives_handy']
                ? const Icon(Icons.check)
                : null,
            onTap: () => geraet('waehlen', g['id']),
          ),
        if (aktiv != null && huelle.isNotEmpty)
          ListTile(
            title: Text(context.t('Ohne Hülle')),
            onTap: () => geraet('huelle', aktiv['id']),
          ),
        for (final h in z.huellen)
          ListTile(
            dense: true,
            leading: Icon(Icons.style, color: farbe(h['farbe'])),
            title: Text('${context.t('Hülle')} ${h['muster']}'),
            onTap: aktiv == null
                ? null
                : () => geraet('huelle', aktiv['id'], h['id']),
          ),
      ],
    );
  }
}
