#!/bin/bash
# Remove the slideshow screensaver and go back to Omarchy's stock one.
# Your shell.qml is kept unless you pass --purge.

set -euo pipefail

PURGE=0
[[ ${1:-} == --purge ]] && PURGE=1

IDLE_ID="${USER:-$(id -un)}.idle"
IDLE_DIR="$HOME/.config/omarchy/plugins/$IDLE_ID"
MENU="$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"
MARKER=".installed-by-omarchy-screensaver-slideshow"

pkill -f '[q]uickshell -p .*/screensaver/slideshow/shell.qml' 2>/dev/null || true

echo "==> Restoring Omarchy's idle service"
if [[ -f $IDLE_DIR/$MARKER ]]; then
  # The installer made this clone, so it goes away entirely.
  omarchy plugin disable "$IDLE_ID" >/dev/null 2>&1 || true
  omarchy plugin enable omarchy.idle >/dev/null 2>&1 || true
  rm -rf "$IDLE_DIR"
elif [[ -f $IDLE_DIR/Service.qml ]]; then
  # A clone you already had: put the stock launch and stop commands back.
  python3 - "$IDLE_DIR/Service.qml" <<'EOF'
import re, sys
path = sys.argv[1]
text = open(path).read()
text = text.replace('|| \\"$HOME/.local/bin/omarchy-screensaver-slideshow\\"")', '|| omarchy-launch-screensaver")')
text = re.sub(r'command: \["bash", "-c", "pkill -f \'\[/\]usr/lib/omarchy-screensaver/omarchy-screensaver\'.*?"\]',
              'command: ["pkill", "-f", "[/]usr/lib/omarchy-screensaver/omarchy-screensaver"]', text)
open(path, "w").write(text)
EOF
fi

echo "==> Removing the menu entry"
[[ -f $MENU ]] && sed -i '/"system.screensaver".*omarchy-screensaver-slideshow/d' "$MENU"

echo "==> Removing files"
rm -f "$HOME/.local/bin/omarchy-screensaver-slideshow"
(( PURGE )) && rm -rf "$HOME/.config/omarchy/screensaver/slideshow"

omarchy restart shell >/dev/null 2>&1 || true
echo "Done. Omarchy's stock screensaver is back."
