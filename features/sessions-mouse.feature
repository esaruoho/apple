# Report card — mouse support in bin/sessions (TUI rulebook rule 3). Session 2026-12-11.
Feature: sessions picker — click and scroll with the mouse

  @sim-verified
  Scenario: clicking a row selects it
    Given bin/sessions enables curses.mousemask(ALL_MOUSE_EVENTS | REPORT_MOUSE_POSITION)
    When I left-click the 3rd session row
    Then the ▍ selection bar moves to that row and the picker stays open
    # pty test, X10 mouse bytes: selection moved to the 3rd row (the findterm-TUI session)

  @sim-verified
  Scenario: the wheel moves the selection
    When I scroll down, then up
    Then the selection moves one row down, then back up
    # macOS ncurses 6.0 = mouse API v1: no BUTTON5_PRESSED; wheel-down arrives as
    # REPORT_MOUSE_POSITION (0x8000000) alone, wheel-up as BUTTON4_PRESSED (0x80000) — measured

  @built @untested
  Scenario: clicking the selected row (or double-click) resumes it, like Enter
    # not run in the test: it would really resume a Claude session

  @untested
  Scenario: looks right in Terminal.app and iTerm2 (rule 9 screenshot check) — pending

  @hw-verified
  Scenario: renders cleanly in both Terminal.app and iTerm2
    # screenshot check 2026-12-11, analysis/tui-rulebook-audit-2026-12-11.md
