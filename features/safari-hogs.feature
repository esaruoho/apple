# REPORT CARD: safari-hogs — find, select, close the power-hungry Safari tab
# SESSION >> features/safari-hogs.session.md
# WATCH: bin/safari-hogs commands/safari-hogs.md wiki/concepts/safari-tab-power.md procs tabs front_tabs cputime BURN_JS PROBE_JS select close
# RESULT: see git log -- bin/safari-hogs (direct-push to main, no PR).

Feature: Identify which Safari tab is eating power, and act on it

  @built @hw-verified
  Scenario: Rank Safari processes by energy without side effects
    When I run "safari-hogs procs"
    Then Safari-path WebContent/GPU/Networking/Service-Worker PIDs are ranked by power, CPU, RAM
    And Mail / Keyboard Maestro WebContent processes are excluded
    # cite: bin/safari-hogs safari_pids power procs
    # verified 2026-11-10: pid 53806 9.3 power ranked first of 17

  @built @hw-verified
  Scenario: Map a front tab to its PID by CPU fingerprint
    When I run "safari-hogs tabs"
    Then each window's current tab gets a 400 ms busy loop and the PID whose CPU time jumps is reported
    # cite: bin/safari-hogs tabs BURN_JS cputime
    # verified 2026-11-10: x.com tab -> pid 53806, YouTube tab -> pid 1238

  @built @hw-verified
  Scenario: Background tabs are never JS-probed
    Then a hot PID with no front tab is listed as unmapped instead of waking sleeping tabs
    # cite: bin/safari-hogs tabs orphans

  @built @hw-verified
  Scenario: `worst` never guesses (2026-12-15 rewrite)
    Given "safari-hogs worst" used to jump to the first of N same-site tabs — an old tab
    When the hottest page process is below 5% CPU
    Then it prints "Nothing is hogging" and touches no tab
    When the hog maps to N > 1 tabs on its site
    Then it lists the candidates (current tabs first) and says "Not jumping: I'd be guessing"
    When the mapping is exact (fingerprint) or unique (only tab on the site)
    Then that tab is brought to the front; if it is the current tab it says so
    And "close-worst" asks y/N before closing
    # cite: bin/safari-hogs run_worst verdicts headline
    # verified 2026-12-15: ambiguous chatgpt/annas-archive hogs -> no jump, candidates listed

  @built @hw-verified
  Scenario: Load is rolled up by site
    When several processes serve one site
    Then the report leads with "By site": summed CPU, process count, that site's own tab count,
    And a repeated tab title (e.g. 10 x "DDoS-Guard") is called out
    # cite: bin/safari-hogs by_site fmt_sites
    # verified 2026-12-15: annas-archive.gl 8 processes 71.6% CPU, 57 tabs, 10 "DDoS-Guard"

  @built @hw-verified
  Scenario: Blobs/ hard links resolve to their cache record
    When a process holds a body open as WebKitCache/Blobs/<sha1> instead of Records/…-blob
    Then it is mapped back by inode to its record, so its site is still known
    # cite: bin/safari-hogs record_for_blob
    # verified 2026-12-15: pid 66949 went from "no tab matched" to facebook.com

  @built @hw-verified
  Scenario: Background tabs are never JS-probed
    Then a hot PID with no front tab is listed as unmapped instead of waking sleeping tabs
    # cite: bin/safari-hogs tabs orphans

  @built @untested
  Scenario: Select or close the worst offender
    When I run "safari-hogs worst" the top-scored tab is made current and its window raised
    When I run "safari-hogs close-worst" it asks y/N before closing
    # cite: bin/safari-hogs select close

  @built @hw-verified
  Scenario: Background tabs are attributed by cache-partition site, without JS
    When a busy process hosts no front tab
    Then its mmapped WebKitCache record partitions name the sites it serves
    And all tabs on those sites are listed as candidates (site-level, not tab-level)
    # cite: bin/safari-hogs sites_for_pid all_tabs tabs
    # verified 2026-11-10: pid 27008 -> google.com, 174 candidate tabs

  @built
  Scenario: The walk-down list is retired
    Then `reset` is kept only for compatibility; `worst` keeps no state between runs
    # cite: bin/safari-hogs main reset
