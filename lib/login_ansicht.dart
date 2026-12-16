import 'package:flutter/material.dart';

import 'kern/leitung.dart';
import 'scanner_ansicht.dart';

class LoginAnsicht extends StatefulWidget {
  const LoginAnsicht({
    super.key,
    required this.verbinden,
    required this.koppeln,
    required this.wartet,
    required this.meldung,
  });
  final void Function(Zugang) verbinden;

  /// Signs in to a local game by its pairing link.
  final void Function(String) koppeln;
  final bool wartet;
  final String meldung;

  @override
  State<LoginAnsicht> createState() => _LoginAnsichtState();
}

class _LoginAnsichtState extends State<LoginAnsicht> {
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _passwort = TextEditingController();
  final _serverPasswort = TextEditingController();

  @override
  void dispose() {
    for (final c in [_code, _name, _passwort, _serverPasswort]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _feld(
    String schluessel,
    TextEditingController c,
    String text, {
    bool geheim = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: Key(schluessel),
      controller: c,
      obscureText: geheim,
      autocorrect: false,
      decoration: InputDecoration(
        labelText: text,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Future<void> _scannen() async {
    final link = await ScannerAnsicht.oeffnen(context);
    if (link != null) widget.koppeln(link);
  }

  void _los() {
    // A pasted pairing link needs no account.
    if (istKopplung(_code.text)) {
      widget.koppeln(_code.text);
      return;
    }
    widget.verbinden(
      Zugang(
        code: _code.text.trim(),
        name: _name.text.trim(),
        passwort: _passwort.text,
        serverPasswort: _serverPasswort.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NivOS')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: ListView(
            padding: const EdgeInsets.all(16),
            shrinkWrap: true,
            children: [
              _feld('code', _code, 'Einladungscode'),
              _feld('name', _name, 'Name oder E-Mail'),
              _feld('passwort', _passwort, 'Passwort', geheim: true),
              _feld(
                'serverpasswort',
                _serverPasswort,
                'Serverpasswort (falls nötig)',
                geheim: true,
              ),
              if (widget.meldung.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    widget.meldung,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              FilledButton(
                key: const Key('verbinden'),
                onPressed: widget.wartet ? null : _los,
                child: Text(widget.wartet ? 'Verbinde …' : 'Verbinden'),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Spielst du allein oder als Gastgeber auf dem Computer? '
                  'Dort unter Einstellungen → „Handy-App“ steht der Code, mit dem '
                  'sich NivOS ohne Konto direkt anmeldet.',
                ),
              ),
              FilledButton.icon(
                key: const Key('scannen'),
                onPressed: widget.wartet ? null : _scannen,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Code aus dem Spiel scannen'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
