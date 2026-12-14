#!/usr/bin/env bash
# Adds the app to your menu (./install.sh) or takes it out again (./install.sh --remove).
# Your unlocks in ~/.local/share/gta-achievements are left alone.
set -euo pipefail
here=$(dirname "$(readlink -f "$0")")
entry=${XDG_DATA_HOME:-$HOME/.local/share}/applications/gta-achievements.desktop
if [ "${1:-}" = --remove ]; then rm -f "$entry"; echo "Removed $entry"; exit; fi
command -v qs >/dev/null || command -v quickshell >/dev/null || echo "Note: Quickshell isn't installed yet (https://quickshell.org)"
mkdir -p "$(dirname "$entry")"
cat > "$entry" <<END
[Desktop Entry]
Type=Application
Name=GTA VI Achievements
Comment=What you've unlocked and what's left
Exec="$here/gta-achievements"
Icon=games-achievements
Terminal=false
Categories=Game;
END
echo "Added $entry"
