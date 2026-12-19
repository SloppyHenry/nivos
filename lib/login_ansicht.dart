import 'package:flutter/material.dart';

import 'kern/leitung.dart';
import 'os/thema.dart';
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

  /// Signs in by a link from the game's QR code (Nivo account or offline key).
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
    // A pasted pairing link needs no password.
    if (istKontoKopplung(_code.text) || istKopplung(_code.text)) {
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
      body: Stack(
        children: [
          const Positioned.fill(
            child: Hintergrund(id: 'standard', akzent: Neon.violett),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Container(
                    decoration: glas(context, Neon.violett, staerke: 0.7),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: glas(
                                    context,
                                    Neon.cyan,
                                    radius: 10,
                                    staerke: 0.4,
                                  ),
                                  child: const Icon(
                                    Icons.smartphone,
                                    color: Neon.cyan,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'NivOS',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                    Text(
                                      'Nivo City Companion',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: Neon.textMatt),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Divider(height: 1),
                            const SizedBox(height: 14),
                            const Text(
                              'Starte Nivo City auf dem Computer und melde dich an. Unter '
                              'Einstellungen → „Handy-App“ steht dann der Code: einmal scannen, '
                              'danach folgt NivOS dir in jedes Spiel.',
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              key: const Key('scannen'),
                              onPressed: widget.wartet ? null : _scannen,
                              icon: const Icon(Icons.qr_code_scanner),
                              label: Text(
                                widget.wartet
                                    ? 'Verbinde …'
                                    : 'Code aus dem Spiel scannen',
                              ),
                            ),
                            if (widget.meldung.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  widget.meldung,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                            ExpansionTile(
                              key: const Key('ohne_code'),
                              tilePadding: EdgeInsets.zero,
                              title: const Text(
                                'Ohne Code anmelden (Name und Passwort)',
                              ),
                              childrenPadding: const EdgeInsets.only(top: 8),
                              children: [
                                _feld('code', _code, 'Einladungscode'),
                                _feld('name', _name, 'Name oder E-Mail'),
                                _feld(
                                  'passwort',
                                  _passwort,
                                  'Passwort',
                                  geheim: true,
                                ),
                                _feld(
                                  'serverpasswort',
                                  _serverPasswort,
                                  'Serverpasswort (falls nötig)',
                                  geheim: true,
                                ),
                                FilledButton(
                                  key: const Key('verbinden'),
                                  onPressed: widget.wartet ? null : _los,
                                  child: Text(
                                    widget.wartet ? 'Verbinde …' : 'Verbinden',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
