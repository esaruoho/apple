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
  @hw-verified
  Scenario: "Not this film" (X) culls a whole film per guest; the David "Physics of Tom Bearden" interview is culled for Bearden — next ask returned 10 answers, none from it (2026-12-19)
  @hw-verified
  Scenario: Prev/Next through up to 10 answers (⇧← ⇧→), ← → seek ±5 s, K play/pause — stage shows 1 / 10
  @built
  Scenario: Karaoke — caption split into words, the current word lit as the clip plays; word times ESTIMATED from character share (packs have no word timestamps)
  @built
  Scenario: Select words in the caption + "-" culls them (struck through); playback jumps over culled spans so you watch only what's left; U undoes; fully culled clips drop out of future answers (culls.json)
  @hw-verified
  Scenario: Speak → a video appears, no key press ("Answer when I stop talking", on by default) — `say` "Bearden, what is a scalar wave" auto-answered with 10 clips (2026-12-19)
  @hw-verified
  Scenario: Typed search box — Enter finds every clip containing the words (query words marked), ⌘Enter asks it as a question; results use the same Prev/Next/cull — "phase conjugation" → 1 clip
  @hw-verified
  Scenario: Save as video (E / ⇧E) renders what's left, culls removed, via AVFoundation host-export to ~/Movies/Host/*.mp4 — 83.9 s file written and revealed in Finder
  @hw-verified
  Scenario: Spitting heads — clips with the guest ON CAMERA rank first (host-face: Vision faces on 4 frames per clip, cached in faces.json, warmed in the background) — "what is a scalar wave": 10/10 answers on camera (2026-12-19)
  @hw-verified
  Scenario: Before/after — /context?d=±1 steps to the neighbouring clip of the same film (pos 100/157 shown); the glass carries on into the next part by itself
  @hw-verified
  Scenario: Reels — /reel renders words w0..w1 of the clip to ~/Movies/Host/Reels/*.mp4 + reels.jsonl; a question sharing its words gets the Reel FIRST, played from disk on the glass — "volts coming into the grid" → Reel 1/10 (2026-12-19)
  @hw-verified
  Scenario: Whole film — /film lists every part of the current film in order (157 parts) starting where you are
  @hw-verified
  Scenario: Audit — the packs' stored text often is NOT what the clip says: on-device transcription of 18 sampled Bearden clips matched 3 (tom-talks-tesla 1/6, Pulling Energy 0/6, Floyd Sweet 2/6) (2026-12-19)
  @built
  Scenario: Real words — host-words transcribes every clip's own audio with word times (words.json, warmed in background, ~7 s/clip); answers rank by real words (idf overlap, exact phrase ×2), carry real text + word times, marked verified / unverified
  @built
  Scenario: Precise moment — locate() finds where the asked word is spoken; the glass starts at that sentence; Reels cut on real word times (keep_s)
  @built
  Scenario: Typed "radiant spark by bedini" switches the guest and strips the name from the search
  @untested
  Scenario: Karaoke timing and cull-skip, judged by Esa while watching
  @todo
  Scenario: Answers that are ABOUT the guest rather than BY the guest (corpus issue, freezeflow side)

  @built @verified
  Scenario: Cards beside the guest — whatever is on stage (guest + the question / find words) summons devices, T1 quotes, boards, clips and deep-reads from convey's summon index into a strip under the caption; click opens it (video with sound from its moment, full image, full text). /summon + /media (archive + convey-packs only, byte ranges) — tested on :8791: "Tom Bearden dipole vacuum" → 4 devices (Bearden OU device schematics), 4 quotes, 4 clips; outside paths 404
    # cite: bin/host summon_cards _media · host/stage.html summonFor cardEl openCard · ~/work/convey/convey/summon.py
  @untested
  Scenario: The card strip, judged by Esa during a live show
  @built @verified
  Scenario: The whole film's transcript on the right — from the pack's word-timed <film>.words.json (EFTV2: 15,729 words → 1,083 lines), timestamps per line, the line being spoken lit and kept in view, lines of the current clip brighter; click a line → seek there (inside the loaded clip) or /goto loads the film's clip that holds that second (or the nearest one, said in the status). Show log folded under it.
    # cite: bin/host transcript goto · host/stage.html loadFilm markFilm
  @untested
  Scenario: Transcript follow + click-to-go, judged by Esa

  @built
  Scenario: Full films stream from the Mini — host/film-serve (Cloudcity-Boot pane "Film Serve", :8796, systems.yaml film-serve) serves ONLY video files under convey-packs/*/downloads by stem or YouTube id, with byte ranges; host attaches film_src; Mirror plays the WHOLE film from the second the asked words are said, karaoke follows the clip-spans through the film; falls back to the queued clips when the Mini can't serve it
  @hw-verified
  Scenario: film-serve locally — /films lists, Range bytes=1000-1999 gives 206 with 1000 bytes, a path-traversal request gives 404 (2026-12-19)
  @untested
  Scenario: film-serve live on the Mini, reached from the laptop over Tailscale (cloudcitymacmini:8796)

  # 2026-12-19 evening — "take what's in freezeflow for videos, and make mirror work the same way"
  # (session 6d65abe4-964b-48c1-8fb2-83d7a5cf4baf; comparison: analysis/mirror-lens-state-2026-12-19.md)
  @built @code-verified
  Scenario: The host streams the clip files itself — freezeflow's server does not have to be running
    # bin/host: SELF, H._clip (GET /media/<pack>/<clips|corpus>/<file>, guarded by freezeflow.media_file),
    # H._file (byte ranges); load_voices reads freezeflow.voices() in-process.
    # Test host on :8791: 35 voices; Range bytes=0-999 on a Bearden clip and on an EFTV cut → 206 video/mp4;
    # /media/tom-bearden/clips/..%2Fcorpus.index.json → 404.
    # Not tested with the freezeflow server actually stopped.
  @built @code-verified
  Scenario: Any phrase, across ALL films — not only the guest's own pack
    # bin/host spine_hits → freezeflow.find_clips (the convey spine); cards are "play" cards on the local cut.
    # No person named ("monopole motor") → the exact phrase in any film comes first (EFTV 2, 7, 10).
    # A named guest keeps the floor; other films follow after the guest's first seven.
    # /find lists the guest's clips, then every other film that says it ("radiant": 30).
  @built @code-verified
  Scenario: A weak match says so
    # "bearden, zebra lollipop" → status "Weak match — nothing of Tom Bearden's says that. This is the
    # closest · ⇧→ next · ask again" (the glass shows any status that is not "listening").
    # Weak = no asked word is said in the guest's top ten. The ranker's own "confident" flag is not used:
    # it was sure of nonsense.
  @untested
  Scenario: The three above, seen on the glass itself (Mirror.app was not launched for this change)
  @built @hw-verified
  Scenario: Say something → a video answers, with no key pressed (auto is ON by default again)
    # It was switched off at 15:48 (92be3773: "speech fills the field, Enter sends"), so talking alone did nothing.
    # Test 2026-12-19 19:5x, test host :8791, the Mac's own `say` through the speakers into the mic:
    # "What is a monopole motor" → heard "What is the monopole motor" → Energy From The Vacuum: Part 2-John Bedini.
    # A second sentence spoken during the answer was ignored (_quiet_until, used when no glass reports playback).
    # Seen in the host's state, not on the glass or the stage page.

  @built
  Scenario: A transcript click plays the WHOLE film from the Mini, at that line
    # cite: bin/host goto() → film_src() (host/film-serve on cloudcitymacmini:8796); film_src retries a failed /films lookup after 30 s
    Given the film is on the Mini's film-serve
    When I click a line in the transcript column
    Then the full film plays from that line's start (not the nearest clip), and keeps playing to the end
    # verified 2026-12-21: john-bedini PuVeZL63Hvs, t=300 → src http://cloudcitymacmini:8796/film/PuVeZL63Hvs (206 video/mp4), t0 296.34

  @built
  Scenario: The caption karaoke uses real word times
    # cite: host/stage.html wordTimes() aligns caption words to the film's per-word starts (lines[].w); falls back to the character estimate under 50 % match
    Then each caption word lights at the second it is said
    # verified 2026-12-21: 14/14 words aligned on PuVeZL63Hvs @ 296 s
  @hw-verified
  Scenario: `host-listen --list` names the microphones and `--device <uid>` listens to that one; an unknown one is refused (2027-01-01)
