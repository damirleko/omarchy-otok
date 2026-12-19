#!/usr/bin/env bash
# open <app> <worktree selector> <chat id, or a worker's dispatch> <bot> <pids>: bring forward what a job runs in:
# its workspace or chat in Orca, its session in Claude Desktop, its thread in T3 Code, its Amp thread, or its terminal window.
app="$1"; selector="$2"; chat="$3"; bot="$4"; pids="$5"
here="$(dirname "$0")"
if [ "$app" = claude ]; then
  exec bash "$here/claude-window.sh" open "$chat"
elif [ "$app" = t3 ]; then
  exec bash "$here/t3-window.sh" open "$chat"
elif [ "$app" = amp ]; then
  exec bash "$here/amp-window.sh" open "$chat"
elif [ "$app" = terminal ]; then
  addr=$(hyprctl clients -j | jq -r --arg p "$pids" '($p | split(" ")) as $p | [.[] | select((.pid | tostring) as $x | $p | index($x))][0].address // empty')
  [[ "$addr" =~ ^0x[0-9a-fA-F]+$ ]] && hyprctl dispatch "hl.dsp.focus({ window = \"address:$addr\" })" >/dev/null 2>&1
  exit 0
fi
orca="$HOME/.local/bin/orca-ide"
id='^[A-Za-z0-9][A-Za-z0-9:_-]{0,127}$'
if [[ "$selector" != id:* && "$chat" =~ ^ctx_[0-9a-f]+$ ]]; then  # a worker in the bot's own home
  chat=$("$orca" orchestration worker-show --dispatch "$chat" --full --json 2>/dev/null | jq -r '.result.dispatch.processIncarnation // "" | select(startswith("structured:")) | ltrimstr("structured:")')
fi
if [[ "$selector" == id:* ]]; then
  "$orca" worktree activate --worktree "$selector" >/dev/null 2>&1
elif [[ "$chat" =~ $id && -n "$bot" && "$bot" != -* ]]; then
  "$orca" bot chats open "$chat" --bot "$bot" --focus >/dev/null 2>&1
fi
exec bash "$here/orca-window.sh" focus
