# Report card — mouse support in bin/guidance TUI + opt-in on_mouse in bin/_tui2026.live(). Session 2026-12-11.
# Rulebook: wiki/concepts/tui-rulebook.md rule 3.
Feature: guidance board — click an agent row, click again to bring it to front

  @sim-verified
  Scenario: wheel moves the selection
    Given guidance board_tui runs with T.live(..., on_mouse=on_mouse)
    When the terminal sends SGR wheel-down ESC[<65;x;yM
    Then the selection moves down one agent
    # pty test 2026-12-11: sel agent0 → agent1

  @sim-verified
  Scenario: click selects, click on the selected row fronts that session
    When I left-click an agent row
    Then that agent is selected
    When I left-click the same row again
    Then front_session(tty) runs, same as ⏎
    # pty test: click row 8 → agent2 selected; second click → front_session("/dev/ttys002")

  @sim-verified
  Scenario: mouse reporting is opt-in and always switched off
    Given live() only sends ESC[?1000h ESC[?1006h when on_mouse is given
    Then on exit it sends ESC[?1006l ESC[?1000l before leaving the alt-screen
    # pty test: exit status 0, disable sequence present
    # ocrs / apple-energy / voicebox-status pass no on_mouse → unchanged

  @untested
  Scenario: looks right in Terminal.app and iTerm2
    # screenshot check pending (rulebook rule 9)

  @hw-verified
  Scenario: renders cleanly in both Terminal.app and iTerm2
    # screenshot check 2026-12-11, analysis/tui-rulebook-audit-2026-12-11.md
