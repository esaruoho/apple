# Report card — the talk show: bin/host + host/host-listen.swift + host/stage.html
# Design: analysis/talkshow-videosynth-loop-2026-12-19.md
Feature: You host, the videosynthesizer answers with clips from the vault

  @hw-verified
  Scenario: Live on-device speech → utterances at each ~1.2 s pause (host-listen, SFSpeechRecognizer requiresOnDeviceRecognition) — `say` into the mic came back as "Bearden what is a scaler wave"
  @hw-verified
  Scenario: Space / Answer sends what you said (+ newest Mirror selection) to freezeflow /api/ask; top clip plays from disk on the stage — Bearden clip, score 0.818, played in Safari (2026-12-19)
  @built
  Scenario: Saying a guest's name brings them on stage (guest_from); guest picker on the stage
  @built
  Scenario: Every utterance, guest change and answer is appended to ~/Library/Application Support/Host/show-*.jsonl
  @untested
  Scenario: Mirror selection riding along as context, live with Esa
  @todo
  Scenario: Answers that are ABOUT the guest rather than BY the guest (corpus issue, freezeflow side)
