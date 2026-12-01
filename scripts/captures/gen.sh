#!/usr/bin/env bash
# Records the demo shown on the page with asciinema. The Hero, Write this and
# Keyboard and mouse sections all play this one recording.
# Usage: scripts/captures/gen.sh <path to a TermOxide clone on dev/trunk>
# Needs termoxide (installed as the Write this section of the page shows), the
# wasm32-wasip2 Rust target, asciinema 2 and python3. Writes
# public/captures/hot_reload_app.cast.
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: $0 <path to a TermOxide clone>" >&2; exit 1; }
DEMO="$(cd "$1/demos/hot_reload_app" && pwd)"
HERE="$(cd "$(dirname "$0")" && pwd)"
SITE="$(cd "$HERE/../.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

python3 -I "$HERE/record.py" "$DEMO" "$WORK/hot_reload_app.cast"
# Copied only once recorded, so a failed run leaves the old recording.
cp "$WORK/hot_reload_app.cast" "$SITE/public/captures/"

echo "Done. Play public/captures/hot_reload_app.cast (asciinema play) and check"
echo "that the frame the page stops on (poster in src/data/captures.ts) shows"
echo "what the alt texts there say: the ticks value depends on timing."
