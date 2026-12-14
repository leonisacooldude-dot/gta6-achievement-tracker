#!/usr/bin/env bash
# Takes a picture of the screen with whatever the computer has.
#   screenshot.sh list                    the tools found here, the best one first
#   screenshot.sh TOOL FILE [SCREEN]      TOOL may be "auto"; SCREEN as in "DP-1" (only grim uses it,
#                                         the others take the screen with the mouse, or all of them)
# To add a tool: a name in `order` and a line in `take`. It has to save to FILE without asking anything.
set -u
case ${XDG_CURRENT_DESKTOP:-} in
  *KDE*)          order=(spectacle flameshot gnome-screenshot) ;;   # KWin doesn't let grim in
  *GNOME*|*Cinn*) order=(gnome-screenshot flameshot spectacle grim) ;;
  *)              order=(grim flameshot spectacle gnome-screenshot) ;;
esac
found=(); for t in "${order[@]}"; do command -v "$t" >/dev/null && found+=("$t"); done

take() {
  case $1 in
    spectacle)        spectacle --background --nonotify --current --output "$2" ;;
    grim)             if [ -n "$3" ]; then grim -o "$3" "$2"; else grim "$2"; fi ;;
    flameshot)        flameshot screen --path "$2" ;;
    gnome-screenshot) gnome-screenshot --file="$2" ;;
    *)                return 1 ;;
  esac
}

if [ "${1:-}" = list ]; then printf '%s\n' "${found[@]}"; exit; fi
tool=${1:-auto} file=${2:?no file}
[ "$tool" = auto ] && tool=${found[0]:-}
[ -n "$tool" ] || { echo "no screenshot tool found (${order[*]})" >&2; exit 1; }
mkdir -p "$(dirname "$file")"
export -f take
timeout 15 bash -c 'take "$@"' _ "$tool" "$file" "${3:-}" >/dev/null 2>&1
# Some tools return before the file is there.
for _ in $(seq 30); do [ -s "$file" ] && exit 0; sleep 0.1; done
echo "$tool made no picture" >&2; exit 1
