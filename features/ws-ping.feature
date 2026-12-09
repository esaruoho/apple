# Report card: bin/ws-ping (+ bin/ws-ping.swift)
# Session: 2026-12-09, apple repo, "monitor the windowserver thing correctly"
@built
Feature: ws-ping measures WindowServer responsiveness, the thing a HID Stall actually is

  Background:
    The 5-min ws-snapshot sampler (memory, ports, swap) recorded no difference in the rows
    before the 2026-12-08 22:15-22:25 stall, and the unified log has no hang/watchdog line for it.
    Build-up metrics are context; responsiveness is the event.

  @built
  Scenario: every second, time a WindowServer round-trip
    Given ws-ping is running
    Then each second it calls CGWindowListCopyWindowInfo and times the answer
    And probes over 250 ms are written immediately as SLOW rows to ~/Library/Logs/ws-ping.tsv
    And every minute a MIN row records n, median, max, slow count and max gap between probes

  @untested
  Scenario: a real stall shows up
    Given a Cmd-Tab freeze or HID Stall occurs
    Then ws-ping.tsv shows SLOW rows or a MIN row with a large max_gap_ms at that time
    # Not yet proven: no stall has happened since ws-ping started.
