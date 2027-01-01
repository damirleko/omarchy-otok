#!/usr/bin/env bash
# focus: bring the Orca window forward (start Orca if it is not running)
# settings: bring Orca forward and press its Settings shortcut (Ctrl+, from ~/.orca/keybindings.json)
# update: the same, then find the row for updates there, which Orca scrolls to and marks
# close: close the Orca window
# running: exit 0 when an Orca window is open
addr=$(hyprctl clients -j | jq -r '[.[] | select(.class // "" | test("^orca(-ide)?$"))][0].address // empty')
[[ -z "$addr" || "$addr" =~ ^0x[0-9a-fA-F]+$ ]] || exit 1
# down and up apart, as Omarchy's clipboard keys do: send_shortcut can leave a key stuck
press() {
  local state
  for state in down up; do
    hyprctl dispatch "hl.dsp.send_key_state({ mods = \"$1\", key = \"$2\", state = \"$state\", window = \"address:$addr\" })" >/dev/null 2>&1
    sleep "${3:-0.05}"
  done
}
case "$1" in
  running)
    [ -n "$addr" ] && exit 0 || exit 1 ;;
  focus)
    if [ -n "$addr" ]; then
      hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })" >/dev/null 2>&1
    elif command -v orca-ide >/dev/null 2>&1; then
      setsid -f orca-ide >/dev/null 2>&1
    elif command -v orca >/dev/null 2>&1; then
      setsid -f orca >/dev/null 2>&1
    elif [ -x "$HOME/Applications/orca-linux.AppImage" ]; then
      setsid -f "$HOME/Applications/orca-linux.AppImage" >/dev/null 2>&1
    fi ;;
  settings|update)
    [ -n "$addr" ] || exit 1
    hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })" >/dev/null 2>&1
    sleep 0.3  # the closing card still holds the keyboard
    press CTRL comma
    [ "$1" = update ] || exit 0
    sleep 0.8  # the page loads
    # Ctrl+F goes to the search of the settings, or of whatever page is open: never to a chat's message.
    press CTRL f
    sleep 0.15
    for key in c h e c k space f o r space u p d a t e s; do press "" "$key" 0.005; done
    sleep 0.4  # the results come
    press "" Return ;;
  close)
    [ -n "$addr" ] && hyprctl dispatch "hl.dsp.window.close({ window = \"address:$addr\" })" >/dev/null 2>&1 ;;
esac
exit 0
