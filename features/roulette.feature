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
  @built @untested
  Scenario: one-click 🎲 menu-bar button (AppleToolbox rouletteItem → spinRoulette → bin/roulette)
    Given AppleToolbox is running
    Then a dice icon sits just left of 🧰 (seeded "NSStatusItem Preferred Position roulette"; was hidden under the notch at 5675)
    When I click it
    Then a random tab comes forward (first click: macOS asks to let AppleToolbox control Terminal/iTerm2)
