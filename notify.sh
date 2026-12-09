#!/usr/bin/env bash
# notify <title> <text> <open.sh arguments>: a banner; a click on it opens what it is about.
esc() { local s=${1//&/&amp;}; s=${s//</&lt;}; printf %s "${s//>/&gt;}"; }
name=Orca; icon="$HOME/.local/share/icons/orca-ide.png"
[ "$3" = orca ] || { name=Claude; icon=claude-desktop; }
act=$(timeout 900 notify-send -a "$name" -i "$icon" -A default=Otvori -w -- "$1" "$(esc "$2")")
[ "$act" = default ] && exec bash "$(dirname "$0")/open.sh" "${@:3}"
exit 0
