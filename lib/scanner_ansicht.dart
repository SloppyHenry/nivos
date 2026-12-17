import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'kern/leitung.dart';

/// Scans the pairing QR code from the game's settings ("Handy-App" → "Mit diesem Spiel
/// koppeln") and returns its link; other codes are ignored.
class ScannerAnsicht extends StatefulWidget {
  const ScannerAnsicht({super.key});

  /// Opens the scanner; the link or null if cancelled.
  static Future<String?> oeffnen(BuildContext context) => Navigator.of(context)
      .push<String>(MaterialPageRoute(builder: (_) => const ScannerAnsicht()));

  @override
  State<ScannerAnsicht> createState() => _ScannerAnsichtState();
}

class _ScannerAnsichtState extends State<ScannerAnsicht> {
  final _steuerung = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  bool _fertig = false;
  String _hinweis =
      'Code aus dem Spiel (Einstellungen → Handy-App) ins Bild halten';

  @override
  void dispose() {
    _steuerung.dispose();
    super.dispose();
  }

  void _erkannt(BarcodeCapture fang) {
    if (_fertig) return;
    for (final b in fang.barcodes) {
      final text = b.rawValue ?? '';
      if (istKontoKopplung(text) || istKopplung(text)) {
        _fertig = true;
        Navigator.of(context).pop(text.trim());
        return;
      }
      if (text.isNotEmpty) {
        setState(
          () => _hinweis =
              'Das ist nicht der Kopplungscode (rechter Code im Spiel)',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Code scannen')),
      body: Stack(
        children: [
          MobileScanner(
            controller: _steuerung,
            onDetect: _erkannt,
            errorBuilder: (context, fehler) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Kamera nicht verfügbar: ${fehler.errorCode.name}'),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              color: Colors.black54,
              padding: const EdgeInsets.all(16),
              child: Text(_hinweis, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }
}
