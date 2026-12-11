# TUI rulebook audit — 2026-12-11

Checked against [wiki/concepts/tui-rulebook.md](../wiki/concepts/tui-rulebook.md) by grep
(shared module, cleanup, mouse, terminal awareness). Not yet screenshotted in both apps (rule 9).

| Tool | Shared look `_tui2026` | Colour safe in Terminal.app | Restores terminal | Mouse | Gaps |
|---|---|---|---|---|---|
| findterm-tui | yes (moved onto it today) | yes | yes (`finally`) | yes | none known |
| sessions (curses) | yes (`curses_theme`) | yes | yes (curses) | no | no mouse |
| guidance | yes | yes | yes | no | no mouse |
| apple-energy (`_apple_energy_tui.py`) | yes | yes | yes (`T.live`) | no | no mouse |
| ocrs | yes | yes | yes | no | no mouse |
| voicebox-status | yes | yes | yes | no | no mouse |
| disk-overview | yes | yes | n/a (one-shot print) | n/a | none |
| wav (curses) | **no** — own 8-colour pairs | yes (basic colours) | yes (curses) | no | off the shared look |

Note: `Guidance.app` is a SwiftUI app, not a TUI; `bin/guidance` is the terminal dashboard.
`folder-wordcloud` only mentions curses in a comment; not a TUI.

## Findings

1. **Colour (rule 1): all conform.** `_tui2026` already did the Terminal.app → 256 fallback;
   findterm-tui had its own 24-bit codes (now moved onto `_tui2026`). A duplicate
   `_termcolor.py` was created and removed the same day; the `TUI_COLOR` override now lives in
   `_tui2026`.
2. **wav** is the one tool off the shared look (plain curses pairs). Safe, but inconsistent.
3. **Mouse (rule 3):** only findterm-tui supports clicks. Pickers (sessions, wav) would benefit.
4. **Verification (rule 9):** none of them has been screenshotted in both Terminal.app and iTerm2.

## Follow-up, same day — fixes + screenshot check (rule 9)

- Mouse added: sessions (`2056059c`), guidance (`ed1c328d`, plus opt-in `on_mouse` in `_tui2026.live()`),
  ocrs finished/failed clickable (`39870c9c`), wav (`c992f8f6`, also moved onto `curses_theme`).
- Screenshot check: findterm, sessions, guidance, ocrs, wav each opened in a real Terminal.app
  window AND a real iTerm2 window, captured and looked at. **All 10 render cleanly**: no colour
  blocks, no garbled text; Terminal.app shows its 256-colour approximation on the profile's
  background, iTerm2 the full palette.
- Not checked on screen: actual clicking (tested in a fake terminal only).
- Small gap seen: the `sessions` and `wav` footers don't mention click yet (guidance + ocrs do).
