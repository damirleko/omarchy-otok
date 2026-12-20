#!/usr/bin/env bash
# focus: bring the Claude Desktop window forward (start it if it is not running)
# open <local_id>: open that Code session in Claude Desktop, then bring the window forward
# new | search | last: Claude's own links for a new Code session, session search,
#   and the session worked in last; then bring the window forward
# settings: bring Claude forward and press its Settings shortcut (Ctrl+,)
# draft <H|MUL> <text>: a new Code session in the folder of that Linear team, with the text written in its box (nothing is sent)
# quit: close the Claude Desktop window, which quits the app
addr=$(hyprctl clients -j | jq -r '[.[] | select(.class == "com.anthropic.Claude")][0].address // empty')
[[ -z "$addr" || "$addr" =~ ^0x[0-9a-fA-F]+$ ]] || exit 1
# claude-desktop hands the link to the running app (same as its desktop entry,
# Exec=claude-desktop %U; xdg-open from the bar lost the link).
link() {
  setsid -f claude-desktop "$1" >/dev/null 2>&1
  sleep 0.5
  addr=$(hyprctl clients -j | jq -r '[.[] | select(.class == "com.anthropic.Claude")][0].address // empty')
  [[ "$addr" =~ ^0x[0-9a-fA-F]+$ ]] && hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })" >/dev/null 2>&1
}
case "$1" in
  focus)
    if [ -n "$addr" ]; then
      hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })" >/dev/null 2>&1
    else
      setsid -f claude-desktop >/dev/null 2>&1
    fi ;;
  open)
    [[ "$2" =~ ^local_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]] || exit 1
    link "claude://code/continue?session=$2&source=desktop_action" ;;
  new)      link "claude://code/new?source=desktop_action" ;;
  search)   link "claude://code/search?source=desktop_action" ;;
  last)     link "claude://code/continue?session=last&source=desktop_action" ;;
  draft)
    # The text is somebody else's (the title of a task): only ever an argument, encoded by jq, never run as code.
    case "$2" in
      H)   dir="$HOME/Projekti/horvind-admin" ;;
      MUL) dir="$HOME/Projekti/multiforge" ;;
      *)   exit 1 ;;
    esac
    [ -d "$dir" ] || exit 1
    text="$3"
    [[ -n "$text" && "${#text}" -le 600 && "$text" != /* ]] || exit 1
    folder=$(jq -rn --arg t "$dir" '$t|@uri') || exit 1
    query=$(jq -rn --arg t "$text" '$t|@uri') || exit 1
    link "claude://code/new?folder=$folder&q=$query" ;;
  settings)
    # Claude's own shortcut for Settings is Ctrl+, (CmdOrCtrl+, in the app menu).
    [ -n "$addr" ] || exit 1
    hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })" >/dev/null 2>&1
    sleep 0.3  # the closing card still holds the keyboard
    for state in down up; do
      hyprctl dispatch "hl.dsp.send_key_state({ mods = \"CTRL\", key = \"comma\", state = \"$state\", window = \"address:$addr\" })" >/dev/null 2>&1
      sleep 0.05
    done ;;
  quit)
    # Closing the main window quits Claude Desktop (its tray is off).
    [ -n "$addr" ] && hyprctl dispatch "hl.dsp.window.close({ window = \"address:$addr\" })" >/dev/null 2>&1 ;;
esac
exit 0
