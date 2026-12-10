# ============================================================================
# REPORT CARD — "Find my wife" → Find My, the right tab + the right person
# ============================================================================
#
# THE CONVEY
#   Convey "where is my wife / find my phone" by routing it through AppleBar's one
#   pipeline to Find My. "find" (bare) and "wife"/"where's my wife" mean the wife
#   (Olga); "find devices" means the Devices tab; "find my phone" means the iPhone
#   16 Pro. One tool, three thin capability bindings — not three copies (DRY).
#
# WHAT THIS CARD SPAWNS
#   Codespace : bin/find-my                 (open Find My on a tab — that's the whole job)
#               bin/apple-do                (findwife / finddevices / findphone cases)
#               shared/intents.json         (the three intents — NL routing + suggestions)
#   Thinkspace: features/find-my.session.md (+ this session's transcript)
#   Areaspace : OWNS = turning "find/where is X" into Find My on the right tab+row.
#               MUST NOT TOUCH = the routing brain (apple-intent) or maps-directions.
#
# WHY THIS CARD EXISTS — AND THE HONEST LIMIT
#   Find My has NO person/device deep-link URL (its schemes findmy://, fmf1://, … only
#   open the app), NO AppleScript dictionary, and a sidebar AX tree too slow to traverse
#   (repeated AppleEvent timeouts probing it). So the automation splits cleanly:
#     • RELIABLE  — CLICK the View ▸ People/Devices/Items menu item. (The equivalent
#                   ⌘1/⌘2/⌘3 chord gets SWALLOWED when a device/person row has focus —
#                   it switched on a cold launch but not when Find My was already open on
#                   another tab. The menu click invokes the tab action regardless of focus.)
#                   First WAIT (poll, re-activating) until Find My is truly frontmost, or a
#                   slow cold launch makes the click no-op before the app is up.
#     • IMPOSSIBLE — selecting a SPECIFIC row. Find My accepts NO text input: no search
#                   field, no list type-select. So there is no Apple-supported way to
#                   auto-highlight Olga or the phone. Tab is the whole job; you pick the
#                   row. (An earlier build typed the name as "best-effort type-select" —
#                   that was dead code, removed once confirmed Find My ignores keystrokes
#                   beyond ⌘1/⌘2/⌘3.) The `label` arg is now cosmetic (echo hint only).
#     • SUPERSEDED 2026-12-09 for ROWS: keystrokes can't select a row, but the AX API CAN —
#                   rows are AXStaticText with AXPress. Only System Events was too slow
#                   (and a deep System Events walk CRASHED Find My twice). Direct AXUIElement
#                   reads the whole tree in ~0.1 s → `find-my ping` (bin/findmy-ping.swift).
#
# REPORT-CARD LEGEND
#   @verified  reproduced on a real Mac (screenshot/dry-run cited)
#   @built     wired + runs
#   @note      context, not a claim
#
# RESULT
#   Direct-push to main. New: bin/find-my, this card + session. Changed: bin/apple-do
#   (+3 caps), shared/intents.json (+3 intents). AppleBar unchanged (it reads intents.json;
#   restarted to refresh its suggestion catalog). The wife's name (Olga) + the phone model
#   (iPhone 16 Pro) live in the apple-do bindings, not hardcoded in the tool.
# ============================================================================

Feature: Find My — open the right tab and surface the right person/device

  @verified
  Scenario: "find" and the wife phrasings all route to the wife (Olga)
    Given the apple-intent catalog
    When I say "find" / "wife" / "where's my wife" / "where is olga"
    Then the matched action is `findwife` → `apple-do findwife` → find-my people "Olga"
    # cite: shared/intents.json findwife examples; bin/apple-do findwife case
    # hand-verified 2026-06-04: apple-intent --dry-run for all four → "apple-do findwife"

  @verified
  Scenario: devices and phone phrasings route distinctly
    When I say "find devices" → `finddevices` (Devices tab, no specific row)
    And I say "find my phone" / "find my iphone" → `findphone` → find-my devices "iPhone 16 Pro"
    # cite: shared/intents.json finddevices/findphone; bin/apple-do cases
    # hand-verified 2026-06-04: dry-run → "apple-do finddevices" / "apple-do findphone"

  @verified
  Scenario: it RELIABLY switches tab even when Find My is already open on another tab
    Given Find My's View menu has People/Devices/Items (⌘1/⌘2/⌘3)
    When `apple-do finddevices` runs, then `apple-do findwife` runs
    Then find-my polls until Find My is frontmost, then CLICKS the View ▸ <tab> item
    And the tab switches both ways: People→Devices→People (the keystroke did NOT — it was
      swallowed by the focused device row; the click is focus-independent)
    # cite: bin/find-my (click menu item <menu> of menu bar item "View"; frontmost poll)
    # hand-verified 2026-06-04 (screenshots): Devices→"find wife"→People list shown;
    #   and the earlier keystroke build left it stuck on Devices (the bug this fixes)

  @note
  Scenario: there is NO row selection BY KEYSTROKE — Find My takes no text input
    Given Find My has no search field and no list type-select (only ⌘1/⌘2/⌘3 switch tabs)
    Then find-my switches to the right tab and stops; the target is in the list, you pick it
    And no keystrokes beyond the tab are sent (an earlier "type the name" build was dead code)
    # cite: bin/find-my (click menu item only; no keystroke); confirmed by Esa 2026-06-04
    # this is the honest ceiling — not a TODO; Apple exposes no person/device selection

  @note
  Scenario: one tool, three bindings — DRY, not three near-copies
    Given people/devices/items differ only by which View item to click
    Then bin/find-my <tab> [label] is the single mechanism; findwife/finddevices/findphone
      are thin apple-do bindings that pin the tab (label is a cosmetic echo hint)
    # echoes the reuse-before-rerolling rule raised earlier this session

  @built @hw-verified
  Scenario: "findmy" makes the iPhone play its sound
    Given Find My exposes Devices tab, device rows, "More Info" and "Play Sound,<state>" over AX
    When Esa types findmy (or findphone / myphone / iphone, or find-my ping [device])
    Then bin/findmy-ping presses Devices → the row → More Info → Play Sound via AXUIElement
    And the device name comes from the PRIVATE ~/.config/findmy/devices (key "me")
    # cite: bin/findmy-ping.swift; bin/find-my (ping branch, compiles to ~/.cache/apple/findmy-ping)
    # verified 2026-12-09: button went "Play Sound,Off" → "Play Sound,Connecting…"

  @built
  Scenario: ping can never press Erase or Remove
    Given Play Sound, Erase This Device and Remove This Device share id FMPlatterButton
    Then findmy-ping matches ONLY exact labels (Devices / <name> / More Info / "Play Sound,")
    And any step not found aborts with exit 3 — nothing guessed; --dry-run stops before Play Sound
    # cite: bin/findmy-ping.swift waitFor() matchers

  @built @dry-run-verified
  Scenario: "findolga" plays the sound on Olga's iPhone when she asks
    Given ~/.config/findmy/devices maps olga=<that device's Find My name> (private, not in repo)
    When Esa types findolga
    Then it runs find-my ping olga — same AX path as findmy
    # cite: bin/findolga; verified 2026-12-09 with --dry-run ONLY (reached Play Sound, did not
    # press it — she was driving). First real press is the live test.

  @built @dry-run-verified
  Scenario: works when another device's info panel is already open — and never locates the wrong phone
    Given a previous run left the other phone's info popover open (it HIDES the tab bar)
    When Esa types findolga
    Then findmy-ping first dismisses the popover (AXCancel, else PopoverDismissRegion press)
    And presses Play Sound ONLY when the panel's PrimaryLabel equals the requested name
    # bug found 2026-12-09: before this, findolga aborted "couldn't find the Devices tab" (safe, useless)
    # verified: findmy --dry-run ⇄ findolga --dry-run both directions land on the right panel

  @built @dry-run-verified
  Scenario: device names are private; find<key> is one script; unknown keys are asked for
    Given bin/findme, findmy, findphone, myphone, iphone, findolga are symlinks to bin/find-device
    Then the key is the command name minus "find" (findme/findmy/… → me, findolga → olga)
    And the key resolves through ~/.config/findmy/devices (key=Find My name) — no names in this repo
    And an unknown key, in a terminal, lists Find My's devices (findmy-ping --list), asks for a
      number, and appends key=name to the file; outside a terminal it just says what to add
    And a new person is: add key=name (or just run it and pick), then  ln -s find-device find<key>
    # verified 2026-12-09 with an empty config: prompt → pick → saved → second run no prompt
    # also: switching panels retries the row press once (first findme after findolga missed it)
