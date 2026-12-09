#!/usr/bin/env bash
# reply <to> <text>: Damir's answer from the island. To an Orca session id it goes to that bot's or
# his own chat as if typed there; to bot:<name>, to that bot's main chat; to ask:<id>, to the hook (ask.py) of a question Claude asks.
# Prints "ok", or "error: <why>".
to="$1"; text="$2"
text="${text:0:2000}"
[[ "$text" =~ [^[:space:]] ]] || { echo "error: prazna poruka"; exit 0; }
if [[ "$to" =~ ^ask:([0-9a-f]{32})$ ]]; then
  umask 077
  file="$HOME/.cache/otok/ask/${BASH_REMATCH[1]}.answer"
  printf %s "$text" > "$file.tmp" && mv "$file.tmp" "$file" || { rm -f "$file.tmp"; echo "error: zapis nije uspio"; exit 0; }
  for _ in {1..20}; do
    sleep 0.1
    [[ -e "$file" ]] || { echo ok; exit 0; }
  done
  rm "$file" 2>/dev/null && echo "error: Claude ovdje više ne čeka odgovor" || echo ok
  exit 0
fi
if [[ "$to" =~ ^bot:([^-].{0,59})$ ]]; then
  to=$(cd /tmp && timeout 10 "$HOME/.local/bin/orca-ide" bot chats --bot "${BASH_REMATCH[1]}" --json 2>/dev/null \
    | jq -r 'first(.result.chats[]? | select(.home and .homeOf == "owner" and (.closed | not)) | .id) // empty')
  [[ "$to" ]] || { echo "error: Orca ne nalazi chat tog bota"; exit 0; }
fi
[[ "$to" =~ ^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$ ]] || { echo "error: chat nije pronađen"; exit 0; }
# The CLI would take a leading dash for an option.
[[ "$text" == -* ]] && text=" $text"
out=$(cd /tmp && timeout 15 "$HOME/.local/bin/orca-ide" agent send --id "$to" --text "$text" --json 2>&1)
if printf %s "$out" | jq -e '.ok == true' >/dev/null 2>&1; then
  echo ok
else
  echo "error: Orca nije primila poruku"
fi
