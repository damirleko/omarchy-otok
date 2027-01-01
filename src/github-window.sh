#!/usr/bin/env bash
# focus: bring the GitHub Desktop window forward (start it if it is not running)
addr=$(hyprctl clients -j | jq -r '[.[] | select(.class // "" | test("^GitHub Desktop$"; "i"))][0].address // empty')
[[ -z "$addr" || "$addr" =~ ^0x[0-9a-fA-F]+$ ]] || exit 1
case "$1" in
  focus)
    if [ -n "$addr" ]; then
      hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })" >/dev/null 2>&1
    else
      setsid -f github-desktop >/dev/null 2>&1
    fi ;;
esac
exit 0
