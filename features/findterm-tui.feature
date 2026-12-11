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
