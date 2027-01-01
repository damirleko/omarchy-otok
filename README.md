# Otok

A Dynamic Island for the Omarchy bar: the clock in a pill that shows which AI agent is working and which one needs your answer.

<p align="center"><img src="docs/slike/overview.png" alt="Otok overview with running agents, a pending question, pull requests, notes and AI limits" width="800"></p>

> The interface is in Croatian.

## Features

<table>
<tr>
<td width="50%" valign="top"><img src="docs/slike/pill.png" alt="The pill at rest and while agents work"><br><b>Pill</b>: just a clock at rest, agent icons while they work.</td>
<td width="50%" valign="top"><img src="docs/slike/question.png" alt="Card with a question from Claude and three answers"><br><b>Questions</b>: answer Claude, Orca and T3 Code right from the island.</td>
</tr>
<tr>
<td width="50%" valign="top"><img src="docs/slike/pull-requests.png" alt="List of pull requests with check status"><br><b>Pull requests</b>: your open PRs and their checks.</td>
<td width="50%" valign="top"><img src="docs/slike/linear.png" alt="List of Linear issues"><br><b>Linear</b>: your issues, with state and priority you can change.</td>
</tr>
<tr>
<td width="50%" valign="top"><img src="docs/slike/limits.png" alt="Remaining AI usage limits"><br><b>AI limits</b>: what is left and when it resets.</td>
<td width="50%" valign="top"><img src="docs/slike/notification.png" alt="System notification shown under the pill"><br><b>Notifications</b>: system notifications under the pill.</td>
</tr>
</table>

The overview also has music controls, today's finished work, quick notes, screenshots, clipboard history and a timer.

## Install

```bash
omarchy plugin add https://github.com/damirleko/omarchy-otok --enable
```

Plugins run unsandboxed inside the Omarchy shell, so read the code before you enable one.

## Requirements

- Omarchy with its Quickshell bar and clock widget
- `python3` and `jq`
- For agents: Claude Code (terminal, Claude Desktop or T3 Code), Amp or Orca
- For AI limits: Omarchy's Agents widget (`omarchy.agents`) on the bar
- For pull requests: [GitHub CLI](https://cli.github.com), signed in (`gh auth login`)
- For Linear: a personal API key, saved with `secret-tool` (changing issues needs write access)
- For clipboard history: `wl-clipboard`

## Optional setup

**Linear**

```bash
secret-tool store --label="Otok Linear" service otok account linear
```

Paste the key when it asks.

**Answering Claude from the island**: this hook lets you answer Claude's questions, and allow or deny its commands and file edits, from Otok. Add it to `~/.claude/settings.json`.

```json
{
  "hooks": {
    "PermissionRequest": [
      {
        "matcher": "AskUserQuestion|Bash|Edit|Write",
        "hooks": [
          {
            "type": "command",
            "command": "python3 -I ~/.config/omarchy/plugins/damir.otok/src/ask.py",
            "timeout": 3600
          }
        ]
      }
    ]
  }
}
```

**Notifications**: Otok takes them over only once Omarchy's own are off.

```bash
omarchy plugin disable omarchy.notifications
```

Then paste the block from [`src/tipke-obavijesti.lua`](src/tipke-obavijesti.lua) at the end of `~/.config/hypr/bindings.lua` and run `hyprctl reload`.

## Update and remove

```bash
omarchy plugin update damir.otok
omarchy restart shell
```

```bash
omarchy plugin remove damir.otok
```

If you did the optional setup, undo it too: run `omarchy plugin enable omarchy.notifications`, delete the Otok block from `~/.config/hypr/bindings.lua`, run `hyprctl reload`, and remove the hook from `~/.claude/settings.json`.

## Handy commands

| Command | What it does |
| --- | --- |
| `omarchy-shell otok all` | open or close the overview |
| `omarchy-shell otok list` | open or close the short list |
| `omarchy-shell otok quiet` | toggle Do Not Disturb |
| `omarchy-shell otok keys` | open the overview with keyboard control |
| `omarchy-shell otok state` | print the current state |

## Made for one desktop

Otok is a personal project, and some parts assume the author's setup:

- activity alerts are hard-coded to one collaborator and specific GitHub repositories
- quick notes are saved to `~/Work/inbox.md` (change it with `OTOK_INBOX`)
- the headset card works only with the author's LHub app

## Tests

```bash
tests/sve.sh
```

Runs the Python and QML tests. Details (in Croatian) are in [`tests/README.md`](tests/README.md).
