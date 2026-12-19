import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

/// Timer jobs: the character works the time off on the server, even with the app closed.
class JobsApp extends StatelessWidget {
  const JobsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    final z = n.zustand;
    final jetzt = n.jetzt();
    final schicht = z.schicht(jetzt);
    final laufend = Zustand.karte(z.leben['schicht']);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (z.fehler.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(z.fehler, style: const TextStyle(color: Neon.pink)),
          ),
        if (schicht != null) _Laufend(schicht, laufend),
        for (final j in z.jobs) _Job(j, gesperrt: schicht != null),
      ],
    );
  }
}

String _zeit(int s) {
  final h = s ~/ 3600, m = s % 3600 ~/ 60, sek = s % 60;
  String zwei(int x) => x.toString().padLeft(2, '0');
  return h > 0 ? '$h:${zwei(m)}:${zwei(sek)}' : '$m:${zwei(sek)}';
}

class _Laufend extends StatelessWidget {
  const _Laufend(this.schicht, this.roh);
  final (String, int) schicht;
  final Map<String, dynamic> roh;

  @override
  Widget build(BuildContext context) {
    final dauer = Zustand.zahl(roh['ende']) - Zustand.zahl(roh['start']);
    final anteil = dauer <= 0 ? 1.0 : 1 - schicht.$2 / dauer;
    return Container(
      key: const Key('schicht_laeuft'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: glas(context, Neon.gelb, staerke: 0.9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t('Du arbeitest').toUpperCase(),
            style: pixelStil(Neon.gelb, groesse: 10),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  schicht.$1,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                _zeit(schicht.$2),
                key: const Key('schicht_rest'),
                style: TextStyle(
                  fontFamily: Schrift.mono,
                  fontSize: 22,
                  shadows: textLeuchten(Neon.gelb, 0.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: anteil.clamp(0, 1).toDouble(),
              minHeight: 8,
              color: Neon.gelb,
              backgroundColor: Neon.nacht,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.t('jobs_hilfe'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(
              key: const Key('schicht_beenden'),
              onPressed: () => context.nivos.anfragen('schicht_beenden'),
              child: Text(context.t('Früher aufhören')),
            ),
          ),
        ],
      ),
    );
  }
}

class _Job extends StatelessWidget {
  const _Job(this.j, {required this.gesperrt});
  final Map<String, dynamic> j;
  final bool gesperrt;

  @override
  Widget build(BuildContext context) {
    final z = context.zustand;
    final ab = Zustand.zahl(j['min_ansehen']);
    final fehlt = z.ansehen < ab;
    final ansehen = Zustand.zahl(j['ruf_ansehen']);
    final strasse = Zustand.zahl(j['ruf_strasse']);
    final c = strasse > 0 ? Neon.pink : Neon.cyan;
    String plus(int x) => x > 0 ? '+$x' : '$x';
    return Opacity(
      opacity: fehlt ? 0.5 : 1,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: glas(context, c, staerke: 0.3),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${j['name']}',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      context.geld(Zustand.zahl(j['lohn'])),
                      _zeit(Zustand.zahl(j['dauer'])),
                      if (ansehen != 0)
                        '${context.t('Ansehen')} ${plus(ansehen)}',
                      if (strasse != 0)
                        '${context.t('Straßenruf')} ${plus(strasse)}',
                    ].join(' · '),
                    style: TextStyle(
                      fontFamily: Schrift.mono,
                      fontSize: 12,
                      color: c,
                    ),
                  ),
                  if (ab > 0)
                    Text(
                      '${context.t('ab Ansehen')} $ab',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            FilledButton.tonal(
              key: Key('job_${j['id']}'),
              onPressed: gesperrt || fehlt
                  ? null
                  : () => context.nivos.anfragen('schicht_starten', {
                      'job': j['id'],
                    }),
              child: Text(context.t('Starten')),
            ),
          ],
        ),
      ),
    );
  }
}
