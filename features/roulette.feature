# Report card: bin/roulette — random Terminal/iTerm2 tab to the front
Feature: roulette picks a session to read when too many are open
  @built @hw-verified
  Scenario: list every tab (all windows, tabs, iTerm2 split panes); --agents = Claude/Codex/Gemini/Copilot/aider/opencode only, skipping our own
    When I run "roulette -l"
    Then it lists 33 Claude tabs with /rename name and cwd in ~2 s
  @built @hw-verified
  Scenario: spin raises a random tab with one soft blink (findterm.jump)
    When I run "roulette"
    Then a random tab comes to the front and the line says how many are left
  @built @untested
  Scenario: shuffle bag visits every tab once per round (~/.cache/roulette-seen.json); --reset; agent detection by argv (node-wrapped CLIs), tested on 8 command lines
