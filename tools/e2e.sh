#!/usr/bin/env bash
# End-to-end run on one machine: coordinator, admin service, game server, headless PC client
# and the macOS app. Needs the sibling checkouts; override their paths with the variables below.
#   tools/e2e.sh <work dir>
set -euo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"
SPIEL="${SPIEL:-$APP/../nivo-city}"
SERVER="${SERVER:-$APP/../nivo-city-server}"
KOORD="${KOORD:-$APP/../nivo-city-coordinator}"
W="${1:?work dir}"
rm -rf "$W" && mkdir -p "$W"/{home,koord,npv}
export LANG=en_US.UTF-8
# Test values for the local coordinator only.
NAME=e2eanna
PASSWORT=nur-fuer-den-lokalen-test-1234
GEHEIMNIS=nur-zum-ausprobieren-nicht-im-betrieb-1234
K=http://127.0.0.1:34570
PIDS=()
trap 'kill "${PIDS[@]}" 2>/dev/null || true' EXIT

warte() { # <file> <pattern> <seconds>
  for _ in $(seq "$3"); do
    grep -qE "$2" "$1" 2>/dev/null && return 0
    perl -e 'select undef,undef,undef,1'
  done
  echo "Timeout: '$2' in $1"; tail -20 "$1"; exit 1
}

(cd "$KOORD" && cargo build -q -p npv-liste)
(cd "$SERVER" && cargo build -q -p npv-verwaltung)

NPL_ADRESSE=127.0.0.1:34570 NPL_ADMIN=127.0.0.1:34571 NPL_DATEN="$W/koord" NPL_PRIVAT_ERLAUBT=1 NPL_PRUEFEN=0 \
  "$KOORD/target/debug/npv-liste" >"$W/koord.log" 2>&1 &
PIDS+=($!)
warte "$W/koord.log" "Koordinator auf" 30

NPV_DB="datei:$W/npv/db.json" NPV_DATEN="$W/npv" NPV_WEB_DIR="$SERVER/verwaltung/web" \
  NPV_SCHRIFT_DIR="$SERVER/assets/fonts" NPV_GEHEIMNIS=$GEHEIMNIS NPV_SCHLUESSEL=$GEHEIMNIS \
  NPV_WEB=127.0.0.1:34561 NPV_KOPPLUNG=127.0.0.1:34562 NPV_SPIEL_WS=ws://127.0.0.1:34560 \
  NPV_KOORDINATOR_URL=$K NPV_VERMITTLUNG=$K NPV_RELAY_URL=aus \
  "$SERVER/target/debug/npv-verwaltung" >"$W/npv.log" 2>&1 &
PIDS+=($!)
warte "$W/npv.log" "Einladungscode" 40
CODE=$(grep -oE "NIVO-[2-9A-Z]{4}-[2-9A-Z]{4}" "$W/npv.log" | head -1)
echo "Code: $CODE"

HOME="$W/home" NPC_DIENST_GEHEIMNIS=$GEHEIMNIS godot --headless --path "$SPIEL" -- --server \
  --port 34560 --welt nivos_e2e --dienst ws://127.0.0.1:34562 >"$W/spiel.log" 2>&1 &
PIDS+=($!)
warte "$W/spiel.log" "SERVER bereit" 900

ID=$(curl -fsS "$K/v1/aufloesen/$CODE" | python3 -I -c 'import json,sys;print(json.load(sys.stdin)["id"])')
TOKEN=$(curl -fsS "$K/konto/registrieren" -H 'content-type: application/json' \
  -d "{\"name\":\"$NAME\",\"passwort\":\"$PASSWORT\",\"datenschutz\":true,\"server\":\"nivo://join/$ID\"}" |
  python3 -I -c 'import json,sys;print(json.load(sys.stdin)["token"])')
KONTO=$(python3 -I -c 'import base64,json,sys;p=sys.argv[1].split(".")[0];print("k%d"%json.loads(base64.urlsafe_b64decode(p+"="*(-len(p)%4)))["sub"])' "$TOKEN")

HOME="$W/home" NIVO_KOORDINATOR=$K NIVO_RELAY=aus NIVO_E2E_TOKEN="$TOKEN" godot --headless --path "$SPIEL" \
  -s res://tools/dev/abnahme/nivos_pc.gd -- "$CODE" "$KONTO" "$NAME" "$W" >"$W/pc.log" 2>&1 &
PIDS+=($!)
warte "$W/pc.log" "PC beigetreten|PC FEHLER" 300
grep -q "PC beigetreten" "$W/pc.log"

(cd "$APP" && flutter test integration_test/e2e_test.dart -d macos \
  --dart-define=NIVO_KOORDINATOR=$K --dart-define=NIVO_RELAY=aus --dart-define=E2E_CODE="$CODE" \
  --dart-define=E2E_NAME=$NAME --dart-define=E2E_PASSWORT=$PASSWORT) >"$W/app.log" 2>&1 &
APPPID=$!
PIDS+=($APPPID)
warte "$W/app.log" "E2E APP bereit|Some tests failed|Timeout" 900
touch "$W/start"
warte "$W/app.log" "E2E APP will Ende|Some tests failed" 180
touch "$W/ende"
RC=0; wait $APPPID || RC=$?
touch "$W/fertig"
sed -n 's/^.*E2E BILD //p' "$W/app.log" | head -1 | base64 -d >"$W/app.png" || true
grep -E "E2E APP|All tests passed|Some tests failed|Timeout" "$W/app.log"
grep -E "^PC " "$W/pc.log"
# The route set in the app reached the game too, and so did clearing it.
grep -q "^PC Navi E2E Ziel" "$W/pc.log" || { echo "PC hat die Route nicht bekommen"; RC=1; }
grep -q "^PC Navi leer" "$W/pc.log" || { echo "PC hat das Löschen nicht bekommen"; RC=1; }
exit $RC
