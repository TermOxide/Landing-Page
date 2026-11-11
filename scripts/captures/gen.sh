#!/usr/bin/env bash
# Records the demo captures shown on the page with VHS, in both themes.
# Usage: scripts/captures/gen.sh <path to a TermOxide clone on dev/trunk>
# Needs cargo, vhs and python3. Writes the stills to src/assets/captures and
# the external_app recording to public/captures.
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: $0 <path to a TermOxide clone>" >&2; exit 1; }
DEMOS="$(cd "$1/demos" && pwd)"
HERE="$(cd "$(dirname "$0")" && pwd)"
SITE="$(cd "$HERE/../.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Terminal palettes matched to the page's light and dark themes.
DARK='{ "name": "neutral-dark", "black": "#1b1d22", "red": "#e06c6c", "green": "#8cc279", "yellow": "#e3c06b", "blue": "#6fa8dc", "purple": "#c792ea", "magenta": "#c792ea", "cyan": "#6cc6d0", "white": "#d8d8d8", "brightBlack": "#5c6370", "brightRed": "#f08080", "brightGreen": "#a6d98f", "brightYellow": "#f0d28a", "brightBlue": "#8fbfe8", "brightPurple": "#d7a8f0", "brightMagenta": "#d7a8f0", "brightCyan": "#8ad6de", "brightWhite": "#f4f4f4", "background": "#15171b", "foreground": "#d8d8d8", "selectionBackground": "#2c3038", "cursorAccent": "#15171b", "cursor": "#d8d8d8" }'
LIGHT='{ "name": "neutral-light", "black": "#1d1f23", "red": "#b3261e", "green": "#3d7a2a", "yellow": "#8a6400", "blue": "#1f5fa8", "purple": "#7b3fa0", "magenta": "#7b3fa0", "cyan": "#0f6f7a", "white": "#e8e8e6", "brightBlack": "#6b6f76", "brightRed": "#c9413a", "brightGreen": "#4f8f3a", "brightYellow": "#9e7600", "brightBlue": "#2f72bf", "brightPurple": "#8f53b5", "brightMagenta": "#8f53b5", "brightCyan": "#1a8290", "brightWhite": "#ffffff", "background": "#f7f7f5", "foreground": "#1d1f23", "selectionBackground": "#dcdcd8", "cursorAccent": "#f7f7f5", "cursor": "#1d1f23" }'

# The tapes reach every file through links in $WORK, a path without spaces
# that VHS can type as is.
for demo in external_app external_app_mouse; do
  (cd "$DEMOS/$demo" && cargo build --release --quiet)
  ln -s "$DEMOS/$demo/target/release/$demo" "$WORK/$demo"
done
ln -s "$HERE/clickrelay.py" "$WORK/clickrelay.py"

tape() { # name theme_name theme_json body
  local name=$1 tname=$2 tjson=$3 body=$4
  cat > "$WORK/$name-$tname.tape" <<TAPE
Output "$WORK/$name-$tname.gif"
Set Shell "bash"
Set FontFamily "DejaVu Sans Mono"
Set FontSize 22
Set Width 1280
Set Height 300
Set Padding 28
Set TypingSpeed 0ms
Set Theme $tjson
$body
TAPE
  vhs -q "$WORK/$name-$tname.tape"
}

# Screenshot is taken lazily: the Sleep after it keeps the next key out of it.
KEYS='Hide
Type "clear; '"$WORK"'/external_app"
Enter
Sleep 1s
Show
Sleep 2s
Type "h"
Sleep 400ms
Type "i"
Sleep 600ms
Screenshot "'"$WORK"'/external_app-THEME.png"
Sleep 500ms
Hide
Type "q"'

# clickrelay.py turns the typed "@" into a left click on the button.
MOUSE='Hide
Type "clear; python3 -I '"$WORK"'/clickrelay.py '"$WORK"'/external_app_mouse"
Enter
Sleep 1s
Show
Sleep 2s
Type "k"
Sleep 400ms
Type "@"
Sleep 600ms
Screenshot "'"$WORK"'/external_app_mouse-THEME.png"
Sleep 500ms
Hide
Type "q"'

for t in dark light; do
  json=$DARK; [ $t = light ] && json=$LIGHT
  tape external_app $t "$json" "${KEYS//THEME/$t}"
  tape external_app_mouse $t "$json" "${MOUSE//THEME/$t}"
done

# Copied only once both themes are recorded, so a failed run never leaves
# one theme new and the other old.
for t in dark light; do
  cp "$WORK/external_app-$t.png" "$WORK/external_app_mouse-$t.png" "$SITE/src/assets/captures/"
  cp "$WORK/external_app-$t.gif" "$SITE/public/captures/"
done

echo "Done. Look at the four stills: the tick counter depends on timing, so"
echo "check that both themes of each demo show the same 'ticks:' value and that"
echo "the alt texts in src/data/captures.ts say it. A rare timing glitch can"
echo "garble a line; run the script again if one does."
