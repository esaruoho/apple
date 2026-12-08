# Report card: bin/ws-snapshot — WindowServer pre-stall telemetry
# Spec of record: analysis/windowserver-15.8.3-watch.md ("What we follow")
Feature: Record the WindowServer metrics that precede a stall

  @built @hw-verified
  Scenario: One row of real-footprint metrics
    When I run "bin/ws-snapshot"
    Then a TSV row is appended to ~/Library/Logs/ws-snapshot.tsv with WindowServer real footprint (top MEM), compressed, ports, threads, pageins, GPU memory, swap, pressure level, idle time
    # verified 2026-12-08 15:38 on RayMac, 1.6 s per sample, no root needed

  @built @hw-verified
  Scenario: Periodic sampling
    When I run "bin/ws-snapshot --loop 300"
    Then a row is written every 5 minutes until the process is killed

  @untested
  Scenario: A stall is captured
    Given the sampler was running before a WindowServer watchdog stall
    Then new_ws_reports becomes 1 in the first row after the stall and the preceding rows show the lead-up

  @todo
  Scenario: Footprint via `footprint` (needs root) — not used; top MEM is the non-root equivalent
