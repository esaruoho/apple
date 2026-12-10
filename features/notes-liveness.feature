# Report card: notes-liveness — #tag notes answer in real time
# Implementation: bin/notes-liveness (Boot pane "Notes Liveness"), bin/notes-process (lock-aware delivery)
# Session: notes-liveness.session.md

Feature: The Mini keeps Notes and Shortcuts alive so a #tag note is answered in real time

  Background:
    Given on 2026-12-09 a "#pcc" note from the iPhone sat unanswered for 10+ minutes
    And the cause was the Mini's screen being LOCKED: Notes stopped syncing and the
      "notes-process-append 2" Shortcut hung (45 s timeout, answer left undelivered)

  @built @hw-verified
  Scenario: a failed or unverified append still delivers the answer
    When the Shortcut append raises or the run id is not found in the note
    Then notes-process falls back to a linked "Re: <title>" note (commit 8a74ed49)

  @built @untested
  Scenario: a locked screen skips the Shortcut entirely
    Given ioreg reports CGSSessionScreenIsLocked=Yes
    Then notes-process delivers straight to a "Re:" note without the 45 s wait

  @built @untested
  Scenario: the watchdog restarts a hung or stale Notes
    When Notes is not running, does not answer "count accounts" in 20 s,
      or has been open longer than REFRESH (900 s) with no run in flight
    Then bin/notes-liveness restarts Notes in the background

  @built @untested
  Scenario: the watchdog unhangs Shortcuts
    When the screen is unlocked and "shortcuts list" does not return in 20 s
    Then the Shortcuts helper processes are killed so they relaunch on demand

  @built @untested
  Scenario: a locked screen is announced once
    When the screen becomes locked
    Then a "!pk say" alert is dropped into pakettibot-inbox and the heartbeat says screen=locked

  @todo
  Scenario: the pane runs under Cloudcity-Boot
    Given the "Notes Liveness" tab is compiled into Cloudcity-Boot main.scpt (2026-12-09)
    Then it starts on the next Boot cycle; opening it live failed while the screen was locked

  @built @hw-verified
  Scenario: the answer lands INSIDE the phone note (2026-12-10 08:50)
    Given the iPhone note "Kron negative Resistor #pcc"
    When the Shortcut is given the title with ZTITLE1's '…' and #tags stripped (commits fe7d6989, 5e57419c)
    Then PCC answered in 7 s and status says "appended in note", verified by reading the note
    But the note only reached the Mini after a Notes restart, so REFRESH is now 120 s
