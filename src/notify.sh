#!/usr/bin/env bash
# notify <title> <text> <open.sh arguments>: a banner; a click on it opens what it is about.
# Only while Omarchy shows the notifications: once the island receives them itself (stavka 292), Service.qml
# sends none, and the hint x-damir-otok makes the island drop one that still comes, so it is never there twice.
# The replacements are quoted: bash 5.2 reads an & in an unquoted one as the matched text.
esc() { local s=${1//&/'&amp;'}; s=${s//</'&lt;'}; printf %s "${s//>/'&gt;'}"; }
case "$3" in
  orca) name=Orca; icon="$HOME/.local/share/icons/orca-ide.png" ;;
  amp) name=Amp; icon=amp-desktop ;;
  *) name=Claude; icon=claude-desktop ;;
esac
act=$(timeout 900 notify-send -a "$name" -i "$icon" -h string:x-damir-otok:1 -A default=Otvori -w -- "$1" "$(esc "$2")")
[ "$act" = default ] && exec bash "$(dirname "$0")/open.sh" "${@:3}"
exit 0
