import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

import '../os/umgebung.dart';
import 'gesicht.dart';

/// Selfie as the character: the avatar's monitor face follows the own expression.
class KameraApp extends StatefulWidget {
  const KameraApp({super.key});

  @override
  State<KameraApp> createState() => _KameraAppState();
}

class _KameraAppState extends State<KameraApp> {
  final _bild = GlobalKey();
  GesichtsAtlas? _atlas;
  MimikQuelle? _quelle;
  StreamSubscription<Mimik>? _abo;
  String _zelle = 'neutral';
  bool? _kamera;
  String _hinweis = '';

  @override
  void initState() {
    super.initState();
    GesichtsAtlas.laden().then((a) {
      if (mounted) setState(() => _atlas = a);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_quelle != null) return;
    _quelle = Umgebung.von(context).mimik;
    _quelle!.starten().then((strom) {
      if (!mounted) return;
      _abo = strom?.listen((m) {
        final neu = ausdruck(m);
        if (neu != _zelle) setState(() => _zelle = neu);
      });
      setState(() => _kamera = strom != null);
    });
  }

  @override
  void dispose() {
    _abo?.cancel();
    _quelle?.stoppen();
    super.dispose();
  }

  /// Saves the portrait (never the camera picture) into the app's documents.
  Future<void> _speichern() async {
    final fertig = context.t('Gespeichert');
    final rahmen =
        _bild.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bild = await rahmen.toImage(pixelRatio: 3);
    final png = await bild.toByteData(format: ui.ImageByteFormat.png);
    final ordner = await getApplicationDocumentsDirectory();
    final datei = File(
      '${ordner.path}/nivos_selfie_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await datei.writeAsBytes(png!.buffer.asUint8List());
    if (mounted) setState(() => _hinweis = '$fertig: ${datei.path}');
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nivos;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: RepaintBoundary(
              key: _bild,
              child: Portraet(zelle: _zelle, atlas: _atlas),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.t(
            _kamera == false
                ? 'Keine Kamera auf diesem Gerät. Wähle ein Gesicht von Hand.'
                : 'Das Kamerabild bleibt auf diesem Gerät.',
          ),
          textAlign: TextAlign.center,
        ),
        if (_kamera == false)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            children: [
              for (final z in zellen.take(16))
                ChoiceChip(
                  key: Key('zelle_$z'),
                  label: Text(z),
                  selected: z == _zelle,
                  onSelected: (_) => setState(() => _zelle = z),
                ),
            ],
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _speichern,
          child: Text(context.t('Foto speichern')),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('profilbild'),
          onPressed: () => n.einstellen('profilbild', _zelle),
          child: Text(context.t('Als Profilbild')),
        ),
        if (n.zustand.handy['profilbild'] != null)
          Center(
            child: SizedBox(
              width: 72,
              child: Portraet(
                zelle: '${n.zustand.handy['profilbild']}',
                atlas: _atlas,
              ),
            ),
          ),
        if (_hinweis.isNotEmpty) Text(_hinweis),
      ],
    );
  }
}
