import 'dart:math';

import 'package:flutter/material.dart';

import '../os/thema.dart';

/// Small store apps without server state.
class RechnerApp extends StatefulWidget {
  const RechnerApp({super.key});

  @override
  State<RechnerApp> createState() => _RechnerAppState();
}

/// Evaluates `a op b op c` from left to right; null if it cannot.
double? rechnen(String ausdruck) {
  final teile = RegExp(r'\d+(\.\d+)?|[+\-×÷]')
      .allMatches(ausdruck)
      .map((m) => m[0]!)
      .toList();
  var wert = teile.isEmpty ? null : double.tryParse(teile.first);
  for (var i = 1; wert != null && i + 1 < teile.length; i += 2) {
    final b = double.tryParse(teile[i + 1]);
    if (b == null) return null;
    wert = switch (teile[i]) {
      '+' => wert + b,
      '-' => wert - b,
      '×' => wert * b,
      _ => b == 0 ? null : wert / b,
    };
  }
  return wert;
}

class _RechnerAppState extends State<RechnerApp> {
  String _eingabe = '';

  void _taste(String t) => setState(() {
    if (t == 'C') {
      _eingabe = '';
    } else if (t == '=') {
      final w = rechnen(_eingabe);
      _eingabe = w == null ? '' : '$w'.replaceFirst(RegExp(r'\.0$'), '');
    } else {
      _eingabe += t;
    }
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          _eingabe.isEmpty ? '0' : _eingabe,
          style: Theme.of(context).textTheme.displaySmall,
        ),
      ),
      Expanded(
        child: GridView.count(
          crossAxisCount: 4,
          childAspectRatio: 1.4,
          children: [
            for (final t in '789÷456×123-C0=+'.split(''))
              TextButton(onPressed: () => _taste(t), child: Text(t)),
          ],
        ),
      ),
    ],
  );
}

class WuerfelApp extends StatefulWidget {
  const WuerfelApp({super.key});

  @override
  State<WuerfelApp> createState() => _WuerfelAppState();
}

class _WuerfelAppState extends State<WuerfelApp> {
  final _zufall = Random();
  int _zahl = 6;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => setState(() => _zahl = _zufall.nextInt(6) + 1),
    child: Center(
      child: Text('⚀⚁⚂⚃⚄⚅'[_zahl - 1], style: const TextStyle(fontSize: 160)),
    ),
  );
}

class NeonlichtApp extends StatefulWidget {
  const NeonlichtApp({super.key});

  @override
  State<NeonlichtApp> createState() => _NeonlichtAppState();
}

class _NeonlichtAppState extends State<NeonlichtApp> {
  static const _farben = [Neon.pink, Neon.cyan, Neon.gruen, Neon.gelb];
  int _i = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _i = (_i + 1) % _farben.length),
    child: ColoredBox(color: _farben[_i], child: const SizedBox.expand()),
  );
}
