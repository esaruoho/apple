# Report card: our on-device FM CLI renamed fm -> ccfm, so bare `fm` is Apple's /usr/bin/fm
# Innards: bin/ccfm, bin/ccfm.swift, bin/fm-worker, bin/overlay-ask, config/notes-dispatch.json (#applefm),
#          harness/lib/harness/config.py, commands/fm.md
# Session: features/ccfm-rename.session.md

Feature: ccfm is ours, fm is Apple's
  macOS 27 ships Apple's own `fm` CLI (/usr/bin/fm: respond/chat, --model system|pcc).
  Ours shadowed it in PATH, so `fm` meant two different tools. Ours is now `ccfm`.

  @hw-verified
  Scenario: on the Mini, bare fm is Apple's
    When I run "which -a fm" on CloudcityMacMini
    Then it prints only /usr/bin/fm
    # verified 2026-12-09; apple/bin/fm no longer exists

  @hw-verified
  Scenario: ccfm still answers, on the Mini and via fmremote from the laptop
    When I run 'ccfm "say hi in 3 words"'
    Then it prints "Hello, how are you?"
    # verified 2026-12-09 on the Mini (macOS 27) and the laptop (macOS 15.8 -> fmremote -> Mini)

  @built
  Scenario: every caller that executed bin/fm now executes ccfm
    Then fm-worker, overlay-ask, #applefm (notes-dispatch), harness reason.local_cmd and /fm use ccfm
    # brain NAMES "fm" in convey routing stay: they go through fm-submit/fm-service, never bin/fm

  @untested
  Scenario: #applefm in Notes answers end to end through ccfm
    # edited, not yet run through a real Notes hashtag
