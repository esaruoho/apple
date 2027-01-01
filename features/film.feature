# Report card: bin/film — show any archive film in VLC, streamed from the Mini
Feature: film — "show me this video" without the film on the laptop

  @built @hw-verified
  Scenario: Open a film by words, at a time, streamed from the Mini
    # cite: bin/film cmd_open → VLC --start-time, URL host/film-serve (cloudcitymacmini:8796/film/<stem>)
    Given film-serve runs on the Mini (systems.yaml film-serve, Cloudcity-Boot pane "Film Serve")
    When I run `film eftv 2 bedini 20:00`
    Then VLC plays Energy from the Vacuum part 2 from 20:00, seekable anywhere (HTTP byte ranges)
    # verified 2026-12-25: uJRNEChwNw4 played from 20:03; Esa: "i was able to stream it with vlc"

  @built @hw-verified
  Scenario: Claude follows along
    # cite: bin/film cmd_now → VLC http interface 127.0.0.1:8798 + /words/<stem> from the Mini
    When I run `film now`
    Then it prints the film, the position, and the words being said around that second
    # verified 2026-12-25: "at 20:03 / 2:12:39 … I met Tom through a set of crystals …"

  @built @hw-verified
  Scenario: Find where words are said
    # cite: bin/film cmd_say
    When I run `film say <words>` Then it lists the times those words are spoken in the current film
    And when they are never said it says so, and with nothing playing it says to open a film first
    # verified 2027-01-01 on EFTV 16: "energy" -> 15:08, 15:09; "the vacuum" -> 16:08. First run crashed:
    # the argument was named words, hiding the words() transcript function. Renamed to said.

  @built @hw-verified
  Scenario: EFTV video lives only on the Mini
    # ~/work/convey-packs/.stignore (local-only) ignores /eftv-*/**.mp4 etc. + /john-bedini/corpus/eftv-*/**.mp4
    # verified 2026-12-25: 3,966 files / 54.3 GB removed from the laptop after Syncthing marked them ignored;
    # global folder size unchanged (785.6 GB), Mini needBytes 0, film still streams (206).

  @built @hw-verified
  Scenario: The picker — `film` with no arguments
    # cite: bin/film tui() on bin/_tui2026.py curses_theme/curses_box (rulebook wiki/concepts/tui-rulebook.md)
    Given the film list loads from the Mini in a background thread
    Then every film is listed, EFTV in episode order, each with who is in it (from the person packs' corpus/eftv-NN-<who> folders)
    And typing filters by title, person or YouTube id ("bedini crystal" → EFTV 27 Crystal Battery Basics)
    And the preview shows length + the opening words from the Mini's transcript
    And ⏎ / double-click streams it in VLC, @ asks for a start time, a live bar shows position + the words being said
    # verified 2026-12-27 headless in a 120×36 pty (pyte): list, preview, filter, arrows. ⏎ shares play() verified 2026-12-25.
    # 2027-01-01 screenshots: features/film-shots/film-terminal.png (Terminal.app, 256 colours, preview pane)
    # and features/film-shots/film-iterm.png (iTerm2 24-bit, narrow window: preview hidden, list intact).

  @built @hw-verified
  Scenario: Copies are hidden, different qualities are kept and labelled
    # cite: bin/film dedupe()
    Given two entries with the same title (EFTV: same episode number) and the same YouTube id
    When their sizes are within 10% Then only one is listed (Energy from the Vacuum 12 laptop-copy hidden)
    And when the sizes differ both stay, tagged [HD, N MB] / [SD, N MB] (EFTV 3: 953 vs 145 MB; EFTV 23: 1334 vs 803 MB)
    And a lone yt-dlp audio stream (.f251 etc.) is tagged [audio only]; a .<who>-speaks file is tagged [speaker cut]
    And same titles with different ids outside EFTV (Timtron re-uploads) are different videos and stay
    And one YouTube id filed in two folders is one film: it joins its EFTV episode, and an audio-only
      stream is hidden once a video of the same id exists
    # 2027-01-01: EFTV 4 showed only its .f251 audio; the 3.86 GB video was in howard-johnson/. Now one entry.


  @built @hw-verified
  Scenario: The Mini's film-serve falls back to the whisp transcripts
    # cite: host/film-serve scan_whisp/whisp_words, /words/<stem>
    Then a film with no words.json gets its whisp-transcripts transcript (segment-timed, words spread per segment)
    # verified 2026-12-27 on cloudcitymacmini:8796 after a pane restart: 48 of 49 EFTV served (22 word-timed + 26 whisp);
    # the one missing is the duplicate EFTV 3 copy ja5mcEOarTg. Startup scan takes ~1 min before it answers.
