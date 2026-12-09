#!/usr/bin/env bash
# focus: bring the Amp app forward (start it if it is not running)
# open <thread id>: open that thread, then bring the app forward. The Linux app takes no thread
#   as an argument: the link goes through the browser, which hands it to the app once
#   "Open Links in the Linux App" is on (Amp: Settings > Appearance); else the browser shows it.
# The app's window class is not known for sure, so any class named amp (amp-desktop, Amp, ...) counts.
window() { hyprctl clients -j | jq -r '[.[] | select(.class // "" | test("(^|[.-])amp($|[.-])"; "i"))][0].address // empty'; }
addr=$(window)
[[ -z "$addr" || "$addr" =~ ^0x[0-9a-fA-F]+$ ]] || exit 1
focus() { [[ "$addr" =~ ^0x[0-9a-fA-F]+$ ]] && hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })" >/dev/null 2>&1; }
case "$1" in
  focus)
    if [ -n "$addr" ]; then focus; else setsid -f amp-desktop >/dev/null 2>&1; fi ;;
  open)
    [[ "$2" =~ ^T-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]] || exit 1
    setsid -f xdg-open "https://ampcode.com/threads/$2" >/dev/null 2>&1
    sleep 2  # the browser hands the link over
    addr=$(window)
    focus ;;
esac
exit 0
