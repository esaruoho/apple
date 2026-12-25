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

  @built @untested
  Scenario: Find where words are said
    # cite: bin/film cmd_say
    When I run `film say <words>` Then it lists the times those words are spoken in the current film

  @built @hw-verified
  Scenario: EFTV video lives only on the Mini
    # ~/work/convey-packs/.stignore (local-only) ignores /eftv-*/**.mp4 etc. + /john-bedini/corpus/eftv-*/**.mp4
    # verified 2026-12-25: 3,966 files / 54.3 GB removed from the laptop after Syncthing marked them ignored;
    # global folder size unchanged (785.6 GB), Mini needBytes 0, film still streams (206).
