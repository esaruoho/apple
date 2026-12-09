# Report card: bin/notes-dispatch — ONE watcher for every Notes hashtag brain (2026-12-05)
# Esa: "can't we make it a dispatch that just reads for #process #mlx #rest #applefm #zbook #groq #puter and all of them?"
# "make it so that when cloudcity-boot boots, it boots to this dispatch … this needs to be codified."
# Innards: bin/notes-dispatch · config/notes-dispatch.json · bin/notes-process (build_parser, one_pass)
#          brains: bin/notes-brain (--only) · bin/mlx-brain · bin/ccfm · bin/zbook-brain · bin/cloud-brain (groq/deepseek/puter)
#          bin/multi-brain · bin/rfz-brain · comms/cloudcity-boot/main.applescript tab "Notes Dispatch"
Feature: notes-dispatch

  @built @sim-verified
  Scenario: One registry, one process, one thread per tag
    Given config/notes-dispatch.json maps each hashtag to notes-process arguments
    When notes-dispatch starts
    Then every tag runs its own notes-process loop in a thread, so a slow brain never delays a fast one
    And `notes-dispatch --list` prints each tag, its brain and who holds its lock

  @built @hw-verified
  # 2026-12-05 22:5x on the Mini: dispatcher pid took only the free #zbook + #puter; the 9 tags held by old panes were left alone.
  Scenario: Never two answers for one tag
    Given a tag's lock /private/tmp/cloudcity-notes-<tag>.lock is held by a live per-tag pane
    Then the dispatcher skips that tag and retries every 60 s, taking over when the pane stops

  @built @untested
  Scenario: A new tag or device is one line
    When a tag is added to config/notes-dispatch.json
    Then the running dispatcher starts it within 60 s, with no restart and no boot-app edit

  @built @untested
  Scenario: Cloudcity-Boot starts the dispatcher
    Then the boot app opens ONE tab "Notes Dispatch" instead of the nine per-tag tabs

  @built @hw-verified
  # 2026-12-05: Puter said 'credits used up' -> exit 75 (parked), as designed. A real Puter answer awaits new credits.
  Scenario: #puter — Puter frontier models, no reroute
    Then bin/cloud-brain --brain puter asks Puter (Qwen 3.8 Max / DeepSeek V4 Pro / GPT-OSS 120B)
    And when Puter cannot answer (no credits / no token) it exits 75: the note is parked and retried, never answered by another model

  @built @hw-verified
  Scenario: #rfz — Flubuild (#rest) + MLX Qwen + ZBook + Apple FM in one note
    Then bin/rfz-brain appends four labelled sections; multi-brain answered all four on the Mini in 23 s (2026-12-05)
