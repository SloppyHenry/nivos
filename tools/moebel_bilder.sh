#!/usr/bin/env bash
# Copies the furniture pictures of the game's catalog into the app (assets/moebel), so the
# shop and furnishing apps show the same thumbnails as the game's editor.
#   tools/moebel_bilder.sh [game checkout]
set -euo pipefail
APP="$(cd "$(dirname "$0")/.." && pwd)"
SPIEL="${1:-$APP/../nivo-city}"
mkdir -p "$APP/assets/moebel"
cp "$SPIEL"/assets/textures/furniture_thumbs/*.png "$APP/assets/moebel/"
echo "$(ls "$APP/assets/moebel" | wc -l | tr -d ' ') Bilder"
