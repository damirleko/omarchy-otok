#!/usr/bin/env bash
# reply <to> <text>: answer from the island. To an Orca session id it goes to that
# chat as if typed there; to ask:<id>, to the hook (ask.py) of a question Claude asks.
# Prints "ok", or "error: <why>".
to="$1"; text="$2"
# The shell may start this without a UTF-8 locale: bash would cut by bytes and the end of "čćšž" would be lost.
export LC_ALL=C.UTF-8
# The JSON answers of up to four questions (ask.py) may be longer; anything else to a question is cut at 2000. To a chat of
# Orca 2400: Damir's 2000 characters come after "Odgovor na stavku #N: <120 characters>" and two newlines (Service.qml,
# watch.py `about`; 150 at most), which must not take the end of his words.
if [[ "$to" =~ ^ask: && "$text" == '{"a":'* ]]; then text="${text:0:20000}"; elif [[ "$to" =~ ^ask: ]]; then text="${text:0:2000}"; else text="${text:0:2400}"; fi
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
[[ "$to" =~ ^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$ ]] || { echo "error: chat nije pronađen"; exit 0; }
# The CLI would take a leading dash for an option.
[[ "$text" == -* ]] && text=" $text"
orca_cli=""
if [[ -x "$HOME/.local/bin/orca-ide" ]]; then
  orca_cli="$HOME/.local/bin/orca-ide"
elif orca_cli=$(command -v orca-ide 2>/dev/null); then
  :
elif orca_cli=$(command -v orca 2>/dev/null); then
  :
elif [[ -x "$HOME/.config/orca/linux-orca-cli-shim/orca-ide" ]]; then
  orca_cli="$HOME/.config/orca/linux-orca-cli-shim/orca-ide"
elif [[ -x "$HOME/.config/orca/linux-orca-cli-shim/orca" ]]; then
  orca_cli="$HOME/.config/orca/linux-orca-cli-shim/orca"
else
  echo "error: Orca nije pronađena"
  exit 0
fi
out=$(cd /tmp && timeout 15 "$orca_cli" agent send --id "$to" --text "$text" --json 2>/dev/null)  # a warning on stderr is not an answer
if printf %s "$out" | jq -e '.ok == true' >/dev/null 2>&1; then
  echo ok
else
  echo "error: Orca nije primila poruku"
fi
