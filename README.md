# NivOS

Companion phone app for Nivo City (Flutter). Phase 1: log in, connect to a server by invite code,
see money, reputation, the running shift and contacts with live updates.

Protocol: `docs/companion/PROTOCOL.md` in the game repository. The iroh connection is the Rust
crate in `rust/` (bridged with flutter_rust_bridge 2.13); `rust/src/fern/` is copied from the game.

```bash
flutter run -d macos
```

For a local coordinator add `--dart-define=NIVO_KOORDINATOR=http://127.0.0.1:24570
--dart-define=NIVO_RELAY=aus`.

A game on a computer (single player or hosting) needs no server: Settings → "Handy-App" in the
game shows a pairing QR code; scan it on the login screen ("Code aus dem Spiel scannen"), in
Settings → Konto, with the phone camera (opens `nivo://handy/…` in the app) or paste the link
into the code field. The link is kept as the session (`lib/kern/leitung.dart`, `Sitzung.lokal`).
Live check against a running game: `NIVO_KOPPLUNG=<link> cargo test -- --ignored kopplung_echt`
in `rust/`.

Checks: `flutter analyze`, `flutter test`, `cargo test` in `rust/`. After changing `rust/src/api/`
run `flutter_rust_bridge_codegen generate`.

## Phase 2: the phone interface

`lib/kern` (login, connection, state), `lib/os` (lock screen, home, theme, texts), `lib/apps`.
The login is kept in Keychain / Keystore as the coordinator's tokens, never the password: a
one-hour token, renewed every 20 minutes, and a device token that buys new ones for 90 days after
the last use. Logging out ends the device token at the coordinator. A coordinator without device
logins still works; then the password is needed again after a pause of more than an hour. The camera
app tracks the face with ML Kit on Android and iOS only; the picture never leaves the device.

Look: the game's fonts (Silkscreen for titles and labels, IBM Plex for text; `assets/fonts`, SIL
OFL) and `NeonPalette` colours with glow. App icons are 12 × 12 pixel glyphs (`lib/os/symbole.dart`)
on rounded squares. Long-press an icon or widget on the home screen to move it (also into and out
of the four-place dock); in edit mode widgets can be added and removed. The layout lives in the
server's `handy.anordnung`: grid entries, the marker `_dock`, then the dock; widgets are `w.<kind>`
(`lib/os/anordnung.dart`). Settings are split into sub-pages; Apps → an app → Uninstall.
Screenshots: `flutter test test/bilder_test.dart --dart-define=BILDER=<dir>
--dart-define=FONTS=<flutter>/bin/cache/artifacts/material_fonts`.

## Phase 4: E-Auto, Laden, Navi

Three apps for the electric car (docs/concepts/PHASE4_MOBIL.md in the game repository):
**E-Auto** shows battery, range, where the car stands and the running charge; **Laden** lists the
charging stations nearest to the car, starts charging where it stands and guides to the others;
**Navi** draws the city map (`stadtplan`) with you (`ort`, every 3 s), the car, the stations and the
route, and sets a goal by tapping the map or a shortcut. The server computes the route and shows it
in the game too. Charging progress between server messages is estimated from the tariff (display
only).

## Cinema

**Kino** controls the cinema hall the character sits in (docs/concepts/KINO.md in the game
repository): play, pause, jump, order the playlist, share control, invite into a private hall. On
Android the YouTube app offers NivOS under "Share" (`MainActivity.kt`, `lib/kern/geteilt.dart`);
elsewhere the link is pasted. The video itself runs in the game only. A server without cinemas
does not list the app; a shared link then gets a short notice.
