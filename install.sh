#!/bin/bash
# Install the slideshow screensaver on an Omarchy machine.
#
#   1. Copies the launcher to ~/.local/bin and the screensaver to
#      ~/.config/omarchy/screensaver/slideshow/ (an existing shell.qml is kept,
#      so your tweaks survive a reinstall; pass --force to replace it).
#   2. Clones Omarchy's idle service (omarchy plugin clone omarchy.idle) and
#      points its screensaver launch and stop commands at the slideshow.
#   3. Points Menu > System > Screensaver at the slideshow.
#   4. Restarts the Omarchy shell so the idle service change takes effect.
#
# Undo everything with ./uninstall.sh.

set -euo pipefail

cd "$(dirname "$0")"
FORCE=0
[[ ${1:-} == --force ]] && FORCE=1

command -v omarchy >/dev/null || { echo "This needs Omarchy (https://omarchy.org)." >&2; exit 1; }
command -v quickshell >/dev/null || { echo "quickshell is not installed." >&2; exit 1; }

BIN_DIR="$HOME/.local/bin"
SAVER_DIR="$HOME/.config/omarchy/screensaver/slideshow"
IDLE_DIR="$HOME/.config/omarchy/plugins/${USER:-$(id -un)}.idle"
MENU="$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"
MARKER=".installed-by-omarchy-screensaver-slideshow"

LAUNCH_STOCK='|| omarchy-launch-screensaver")'
LAUNCH_NEW='|| \"$HOME/.local/bin/omarchy-screensaver-slideshow\"")'
STOP_STOCK='command: ["pkill", "-f", "[/]usr/lib/omarchy-screensaver/omarchy-screensaver"]'
STOP_NEW="command: [\"bash\", \"-c\", \"pkill -f '[/]usr/lib/omarchy-screensaver/omarchy-screensaver'; pkill -f '[q]uickshell -p .*/screensaver/slideshow/shell.qml'; true\"]"
MENU_LINE='  "system.screensaver": {"icon":"󱄄","label":"Screensaver","action":"$HOME/.local/bin/omarchy-screensaver-slideshow"},'

echo "==> Installing files"
install -Dm755 bin/omarchy-screensaver-slideshow "$BIN_DIR/omarchy-screensaver-slideshow"
if [[ -f $SAVER_DIR/shell.qml && $FORCE == 0 ]]; then
  echo "    Keeping your existing $SAVER_DIR/shell.qml (use --force to replace it)"
else
  install -Dm644 shell.qml "$SAVER_DIR/shell.qml"
fi

echo "==> Setting up the idle service"
if [[ ! -d $IDLE_DIR ]]; then
  omarchy plugin clone omarchy.idle >/dev/null
  touch "$IDLE_DIR/$MARKER"
fi
SERVICE="$IDLE_DIR/Service.qml"
replace() { # file old new
  python3 - "$@" <<'EOF'
import sys
path, old, new = sys.argv[1:4]
text = open(path).read()
if new in text:
    sys.exit(0)
if old not in text:
    sys.exit(f"Could not find the expected line in {path}:\n  {old}\n"
             "Omarchy's idle service may have changed; please open an issue.")
open(path, "w").write(text.replace(old, new, 1))
EOF
}
# A clone made for another screensaver may already launch something else.
python3 - "$SERVICE" "$LAUNCH_NEW" <<'EOF'
import re, sys
path, new = sys.argv[1:3]
text = open(path).read()
text = re.sub(r'\|\| \\"\$HOME/\.local/bin/omarchy-screensaver-[a-z]+\\""\)', lambda m: new, text)
open(path, "w").write(text)
EOF
replace "$SERVICE" "$LAUNCH_STOCK" "$LAUNCH_NEW"
replace "$SERVICE" "$STOP_STOCK" "$STOP_NEW"
omarchy plugin enable "${USER:-$(id -un)}.idle" >/dev/null 2>&1 || true

echo "==> Adding the menu entry"
mkdir -p "$(dirname "$MENU")"
[[ -f $MENU ]] || printf '{\n}\n' >"$MENU"
if grep -q '"system.screensaver"' "$MENU"; then
  python3 - "$MENU" "$MENU_LINE" <<'EOF'
import re, sys
path, line = sys.argv[1:3]
text = open(path).read()
text = re.sub(r'^.*"system\.screensaver".*$', lambda m: line, text, count=1, flags=re.M)
open(path, "w").write(text)
EOF
else
  python3 - "$MENU" "$MENU_LINE" <<'EOF'
import sys
path, line = sys.argv[1:3]
text = open(path).read()
i = text.rstrip().rfind("}")
open(path, "w").write(text[:i] + line + "\n" + text[i:])
EOF
fi

echo "==> Restarting the Omarchy shell"
omarchy restart shell >/dev/null 2>&1 || true

echo
echo "Done. Preview it now with: omarchy-screensaver-slideshow"
echo "Tweak it in: $SAVER_DIR/shell.qml (see the Rice knobs at the top)"
