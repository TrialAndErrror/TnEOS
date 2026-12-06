#!/usr/bin/env bash
set -euo pipefail

menu_items=("On" "Off" "— Cancel")

selection=$(printf '%s\n' "${menu_items[@]}" \
  | rofi -dmenu -no-custom -i -p "Toggle Screensaver")

# User canceled with Esc or chose the "Cancel" entry
[[ -z "${selection:-}" || "$selection" == "— Cancel" ]] && exit 0

if [[ "$selection" == "On" ]]; then
  xset +dpms s on
else
  xset -dpms s off
fi
