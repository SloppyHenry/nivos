import 'package:flutter/material.dart';

import '../kern/zustand.dart';
import '../os/thema.dart';
import '../os/umgebung.dart';

const _farben = ['warm', 'kalt', 'pink', 'cyan', 'violett', 'gruen', 'gelb'];
const _farbWerte = {
  'warm': Color(0xFFFFCC85),
  'kalt': Color(0xFF9FE6FF),
  'pink': Neon.pink,
  'cyan': Neon.cyan,
  'violett': Color(0xFFA05CFF),
  'gruen': Neon.gruen,
  'gelb': Color(0xFFFFE14A),
};

/// Mood of the chosen home: light scenes (built-in and own, switch or save), colour and
/// brightness of every lamp, text and colour of every neon sign (`stand.licht`,
/// `stand.schilder`, `stand.szenen`). The game checks and stores everything.
class StimmungKarte extends StatelessWidget {
  const StimmungKarte({super.key, required this.w, required this.aendern});

  final Map<String, dynamic> w;
  final void Function(Map<String, Object?>) aendern;

  @override
  Widget build(BuildContext context) {
    final moebel = Zustand.liste(w['moebel']);
    final lampen = moebel.where((m) => m['nutzung'] == 'lampe').toList();
    final schilder = moebel
        .where((m) => '${m['teil']}'.contains('neonschild'))
        .toList();
    final eigene = Zustand.karte(w['szenen']).keys.toList();
    final aktiv = '${w['szene'] ?? ''}';
    return ExpansionTile(
      key: const Key('stimmung'),
      leading: const Icon(Icons.lightbulb_outline, color: Neon.pink),
      title: Text(context.t('Stimmung')),
      subtitle: Text(
        '${lampen.length} ${context.t('Lampen')} · ${schilder.length} ${context.t('Schilder')}',
      ),
      children: [
        Wrap(
          spacing: 6,
          children: [
            for (final n in ['abend', 'party', 'aus', ...eigene])
              ChoiceChip(
                key: Key('szene_$n'),
                label: Text(n),
                selected: aktiv == n,
                onSelected: (_) => aendern({'art': 'szene', 'name': n}),
              ),
            ActionChip(
              key: const Key('szene_speichern'),
              label: Text(context.t('Szene speichern')),
              onPressed: () => aendern({
                'art': 'szene_speichern',
                'name': 'Szene ${eigene.length + 1}',
              }),
            ),
          ],
        ),
        for (final l in lampen) _Lampe(lampe: l, w: w, aendern: aendern),
        for (final s in schilder) _Schild(stueck: s, w: w, aendern: aendern),
      ],
    );
  }
}

class _Lampe extends StatelessWidget {
  const _Lampe({required this.lampe, required this.w, required this.aendern});

  final Map<String, dynamic> lampe;
  final Map<String, dynamic> w;
  final void Function(Map<String, Object?>) aendern;

  @override
  Widget build(BuildContext context) {
    final uid = '${lampe['uid']}';
    final licht = Zustand.karte(Zustand.karte(w['licht'])[uid]);
    final farbe = '${licht['farbe'] ?? 'warm'}';
    final hell = Zustand.zahl(licht['hell'] ?? 70);
    void setzen(String f, num h) => aendern({
      'art': 'licht',
      'uid': uid,
      'farbe': f,
      'hell': h.clamp(10, 100),
    });
    return ListTile(
      key: Key('lampe_$uid'),
      dense: true,
      title: Text('${lampe['name'] ?? lampe['teil']}'),
      subtitle: Wrap(
        spacing: 4,
        children: [
          for (final f in _farben)
            GestureDetector(
              key: Key('farbe_${uid}_$f'),
              onTap: () => setzen(f, hell),
              child: CircleAvatar(
                radius: f == farbe ? 11 : 8,
                backgroundColor: _farbWerte[f],
              ),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: Key('dunkler_$uid'),
            icon: const Icon(Icons.remove),
            onPressed: () => setzen(farbe, hell - 20),
          ),
          Text('$hell'),
          IconButton(
            key: Key('heller_$uid'),
            icon: const Icon(Icons.add),
            onPressed: () => setzen(farbe, hell + 20),
          ),
        ],
      ),
    );
  }
}

class _Schild extends StatefulWidget {
  const _Schild({required this.stueck, required this.w, required this.aendern});

  final Map<String, dynamic> stueck;
  final Map<String, dynamic> w;
  final void Function(Map<String, Object?>) aendern;

  @override
  State<_Schild> createState() => _SchildState();
}

class _SchildState extends State<_Schild> {
  late final TextEditingController _text;
  String? _farbe;

  String get _uid => '${widget.stueck['uid']}';

  Map<String, dynamic> get _eintrag =>
      Zustand.karte(Zustand.karte(widget.w['schilder'])[_uid]);

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: '${_eintrag['text'] ?? ''}');
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final farbe = _farbe ?? '${_eintrag['farbe'] ?? 'pink'}';
    return ListTile(
      key: Key('schild_$_uid'),
      dense: true,
      title: TextField(
        key: Key('schild_text_$_uid'),
        controller: _text,
        maxLength: 16,
        decoration: InputDecoration(
          labelText: '${widget.stueck['name'] ?? context.t('Neonschild')}',
          counterText: '',
        ),
      ),
      subtitle: Wrap(
        spacing: 4,
        children: [
          for (final f in _farben)
            GestureDetector(
              key: Key('schild_farbe_${_uid}_$f'),
              onTap: () => setState(() => _farbe = f),
              child: CircleAvatar(
                radius: f == farbe ? 11 : 8,
                backgroundColor: _farbWerte[f],
              ),
            ),
        ],
      ),
      trailing: FilledButton.tonal(
        key: Key('schild_setzen_$_uid'),
        onPressed: () => widget.aendern({
          'art': 'schild',
          'uid': _uid,
          'text': _text.text,
          'farbe': farbe,
        }),
        child: Text(context.t('Setzen')),
      ),
    );
  }
}
