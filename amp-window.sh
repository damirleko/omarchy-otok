#!/usr/bin/env bash
# focus: bring the Amp app forward (start it if it is not running)
# open <thread id>: open that thread in the Amp app. amp-desktop takes an ampcode.com link as its
#   argument, hands it to the running app (or starts with it) and brings its window forward,
#   without the browser or its sign-in.
# new: start a new thread (the "New Thread" action of amp-desktop.desktop), in the running app or a new one
# The window class is amp-desktop; any class named amp counts.
# The app runs as the systemd user service amp-desktop.service (Restart=always); amp-desktop-start starts it
# with systemctl --user and hands links and --new-thread to the running app.
start="$HOME/.local/bin/amp-desktop-start"
window() { hyprctl clients -j | jq -r '[.[] | select(.class // "" | test("(^|[.-])amp($|[.-])"; "i"))][0].address // empty'; }
addr=$(window)
[[ -z "$addr" || "$addr" =~ ^0x[0-9a-fA-F]+$ ]] || exit 1
case "$1" in
  focus)
    if [ -n "$addr" ]; then
      hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })" >/dev/null 2>&1
    else
      setsid -f "$start" >/dev/null 2>&1
    fi ;;
  new)
    setsid -f "$start" --new-thread >/dev/null 2>&1 ;;
  open)
    [[ "$2" =~ ^T-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]] || exit 1
    setsid -f "$start" "https://ampcode.com/threads/$2" >/dev/null 2>&1 ;;
esac
exit 0
