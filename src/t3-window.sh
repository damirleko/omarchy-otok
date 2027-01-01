#!/usr/bin/env bash
# focus: bring the T3 Code window forward (start it if it is not running)
# open <environment>/<thread>: open that thread (t3code://threads/<environment>/<thread>), then bring the window forward (once, when it shows; the app is not
#   started a second time); without two ids that look like ids, only the window (started if it is not there)
addr() { hyprctl clients -j | jq -r '[.[] | select(.class == "com.t3tools.T3Code")][0].address // empty'; }
raise() {
  local a; a=$(addr)
  if [[ "$a" =~ ^0x[0-9a-fA-F]+$ ]]; then
    hyprctl dispatch "hl.dsp.focus({ window = \"address:$a\" })" >/dev/null 2>&1
  elif [ -z "$a" ]; then
    setsid -f t3code >/dev/null 2>&1
  fi
}
id='[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
case "$1" in
  open)
    if [[ "$2" =~ ^$id/(mcp:)?$id$ ]]; then
      # t3code hands the link to the running app (its desktop entry: Exec=t3code %U), or starts it with the link: it is
      # not started a second time. The window is raised when it is there, or comes within a few seconds.
      setsid -f t3code "t3code://threads/${2/mcp:/mcp%3A}" >/dev/null 2>&1
      for _ in 1 2 3 4 5 6 7 8 9 10; do
        a=$(addr)
        if [[ "$a" =~ ^0x[0-9a-fA-F]+$ ]]; then raise; break; fi
        sleep 0.5
      done
    else
      raise
    fi ;;
  focus) raise ;;
esac
exit 0
