# Report card: bin/roulette — random Terminal/iTerm2 tab to the front
Feature: roulette picks a session to read when too many are open
  @built @hw-verified
  Scenario: list Claude tabs in Terminal.app + iTerm2, skipping our own
    When I run "roulette -l"
    Then it lists 33 Claude tabs with /rename name and cwd in ~2 s
  @built @hw-verified
  Scenario: spin raises a random tab with one soft blink (findterm.jump)
    When I run "roulette"
    Then a random Claude tab comes to the front and the line says how many are left
  @built @untested
  Scenario: shuffle bag visits every tab once per round (~/.cache/roulette-seen.json); --reset; -a any tab
