# Report card — bin/findterm-tui (2026 TUI of bin/findterm). Session 2026-12-11.
Feature: findterm (TUI by default) — click a terminal tab to jump to it

  @sim-verified
  Scenario: tabs are read once, then filtering is live and in-memory
    Given findterm's collect() dumps every Terminal/iTerm2 tab (+ Claude transcripts)
    When I type a query
    Then match() refilters without another osascript call
    # pty test: 47 tabs in 4.3s; "zzqqxnomatch" → 0 matches; "apple" → hits

  @built @untested
  Scenario: clicking a result row jumps to that tab
    Given mouse reporting is on (DECSET 1000 + SGR 1006)
    When I left-click either line of a result
    Then core.jump() selects that window/tab/pane and blinks it once

  @built
  Scenario: the findterm CLI keeps working after the refactor
    Given search logic moved into collect() + match()
    Then `findterm -l apple` lists the same ranked hits as before

  @sim-verified
  Scenario: the TUI uses colours the current terminal can draw
    Given bin/_tui2026.py fg()/bg() read TERM_PROGRAM (and TUI_COLOR)
    When findterm-tui runs in Terminal.app (TERM_PROGRAM=Apple_Terminal), even with COLORTERM=truecolor
    Then it emits 256-colour codes (ESC[38;5;N) instead of 24-bit
    And in iTerm2 (TERM_PROGRAM=iTerm.app) it emits 24-bit (ESC[38;2;R;G;B)
    # env-matrix test 2026-12-11: Apple_Terminal+truecolor → 38;5;189 ; iTerm.app → 38;2;205;214;244
    # not yet eyeballed in a real Terminal.app window (@hw-verified pending)

  @hw-verified
  Scenario: renders cleanly in both Terminal.app and iTerm2
    # screenshot check 2026-12-11, analysis/tui-rulebook-audit-2026-12-11.md


  # Session 2026-12-26: features/findterm-tui.session.md
  @sim-verified
  Scenario: Ctrl-C quits at once, even while tabs are still being read
    Given App.load() runs core.collect() in a background thread
    When I press Ctrl-C (or Esc) during the read
    Then findterm quits and restores the terminal, and stops its own osascript child
    # pty test 2026-12-26: before 8.45s, after 0.03s

  @sim-verified
  Scenario: Ctrl-C quits when the terminal sends extended key codes
    Given plain_key() decodes kitty ESC[99;5u and xterm ESC[27;5;99~
    Then both quit like a plain Ctrl-C
    # pty test 2026-12-26: kitty form never exited before; both 0.03s after

  @sim-verified
  Scenario: the query can be corrected while tabs are being read
    When I start `findterm korn` and retype it to "kron" during the read
    Then the finished read shows the matches for "kron"
    And pressing down on an empty list does not crash
