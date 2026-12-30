# Report card: SayTV: say a word, the Mac and the Apple TV draw it (2026-12-28)
# Session: features/saytv.session.md
# Innards: saytv/ (Mac app + tvOS app + AirPlay script), bin/saytv (the command)
Feature: Press a button, say "circle", a circle appears on the living-room Apple TV
  @built @hw-verified
  Scenario: one command puts SayTV on the Apple TV
    # bin/saytv go → saytv/SayTV.app + saytv/airplay.applescript (Control Centre ▸ Screen Mirroring, by identifier)
    # SayTVView.swift unmirror() + placeWindow(): AirPlay mirror → separate display → window full screen there
    When `saytv go` is run with "Living Room AppleTV" asleep on the network
    Then after about 11 s the app reports its window full screen on "Living Room AppleTV (AirPlay)"
    And a capture of that display shows the picture with no window bar (green heart, 2026-12-28)
  @built @hw-verified
  Scenario: `saytv off` takes it off the TV
    # leaves full screen first (/screen?home=1), then unticks the device; the AirPlay display was gone afterwards
  @built @hw-verified
  Scenario: the app survives AirPlay connecting and disconnecting
    # shared/Dictation.swift: fresh AVAudioEngine on every start (a stale input format aborted the app twice, 12:45 and 12:46)
    # off → go → 45 s → off → go on 2026-12-28: still running, no new crash report
  @built @hw-verified
  Scenario: the Mac app hears the word itself, in English
    # shared/Dictation.swift (OnDeviceDictation, now with a locale); SayTVView.swift startListening()
    # "red heart", "green circle", "blue square" played through the speakers were drawn; Esa: "i got a square circle triangle and a red heart"
  @built @hw-verified
  Scenario: Finnish works: "keltainen sydän" → heart; `saytv lang fi` and saying "Finnish" switch the language
    # one language at a time: two on-device recognitions at once silence each other (kAFAssistantErrorDomain 1101/1110)
  @built @untested
  Scenario: saying "englanti" switches back to English
    # in SayState.languageSwitch and tested there; the one spoken trial (synthetic voice) was not picked up
  @built @sim-verified
  Scenario: spoken text becomes a picture
    # saytv/SayTVCore.swift SayState.apply; saytv/saytv-tests.swift (run first by saytv/build.sh)
    Then "a circle" shows a circle; "blue star" a blue star; "punainen ympyrä" a red circle; "clear"/"tyhjennä" nothing
    And a language or country name shows its flag ("suomi" 🇫🇮, "englanti" 🇬🇧, "ruotsi" 🇸🇪)
    And in a growing transcript the last word wins, and noise words do not re-apply old ones
  @built @hw-verified
  Scenario: what was heard is written under the picture as wide as the screen allows
    # SayTVView.swift; seen on rendered frames and on the TV display capture
  @built @sim-verified
  Scenario: Help shows the one shared donation list (Mac: AppHelpView; TV size: SayTVHelp from SupportLinks)
  @built @sim-verified
  Scenario: the tvOS app compiles (saytv/build.sh --tv → BUILD SUCCEEDED, unsigned)
  @built @sim-verified
  Scenario: the Mac app sends its picture to every SayTV app on an Apple TV
    # SayTVRelay in saytv/SayTVServer.swift (NWBrowser _saytv._tcp); SayState.setPath + /set in SayTVCore.swift
    # /set round trip is in saytv-tests.swift; the browse-and-send has not met a real TV app yet
  @built @untested
  Scenario: the tvOS app installed on an Apple TV (saytv install / launch / --tv)
    # needs the TV paired with Xcode once; never run on a real Apple TV
  @built @untested
  Scenario: another Apple TV on another network
    # nothing in the AirPlay route names a device or a network; tried with one Apple TV only.
    # A TV that is not on the same Apple account may show a code to type on the Mac: not handled.
  @built @hw-verified
  Scenario: the Mac app listens without gaps and follows the language spoken
    # shared/ContinuousDictation.swift: one microphone engine that never stops; a sentence that the
    # current language did not understand is replayed through the other one, and listening moves there.
    # Seen in `saytv log` 2026-12-28: synthetic voices 0.4-0.7 s after the last word; Esa's own Finnish
    # ("Piirrä kettu lumessa", "Piirrä karhu lumessa") understood live; "replay fi 0.1 s … now listening in fi".
  @built @untested
  Scenario: a slow "draw …" sentence is not chopped into pieces, and "piirrä" heard as "Kiira" still draws
    # patience in ContinuousDictation (1.5 s while SayState.wantsMore); SayState.drawMishearings.
    # Logic is in saytv-tests.swift; written after Esa's live attempts failed, not yet tried by voice again.
  @built @hw-verified
  Scenario: "draw a fox in the snow" / `saytv draw …` generates a picture on the Mac canvas
    # SayTVPainter (ImagePlayground ImageCreator) in SayTVMac.swift; about 4 s on this Mac; seen via /snapshot.
    # The app must be in front; Finnish prompts go through SayState.englishPrompt (a word list, not a translator).
  @built @sim-verified
  Scenario: new look: dark canvas, glowing shape, caption as wide as the window, "is it hearing me" badge, app icon
    # SayTVView.swift; rendered frames and a live /snapshot were looked at
  @built @sim-verified
  Scenario: more words: rectangle, oval, pentagon, cross; Finnish endings ("kolmioon", "punaisen ympyrän")
  @built @sim-verified
  Scenario: `saytv log` shows what was heard and what was made of it
  @built @hw-verified
  Scenario: typing works like speaking, in English or Finnish (the line at the bottom of the Mac window, `saytv type …`)
    # TypeBar in SayTVApp.swift; SayState.typedPicture: a shape or flag stays one, any other words are drawn as a picture.
    # Seen in the window 2026-12-28 through /type; the keyboard itself was not pressed by the tester.
  @built @hw-verified
  Scenario: two colours: "sininen ja punainen kolmio" is a triangle half blue, half red
    # SayState.color2 + joiners in SayTVCore.swift; ShapePicture(second:) in SayTVView.swift. Seen in the window, typed.
    # Asked for by a six-year-old, by voice; not yet heard from a child's voice after the change.
  @built @sim-verified
  Scenario: "lila kolmio" is a purple triangle; also ruskea, harmaa, turkoosi, musta, sinipunainen
  @todo
  Scenario: a generated picture also reaches the SayTV app on an Apple TV (only its words are sent)
  @todo
  Scenario: `saytv go <name>` picks one of several Apple TVs (Control Centre exposes no readable name; first one is taken)
  @todo
  Scenario: a hardware button (Loupedeck / Stream Deck) runs `saytv go`
  @todo
  Scenario: Finnish picture sentences are understood by Apple PCC, with the word list as the fallback
    # Tried 2026-12-30 with 8 typed sentences (not a child's voice), convey/features/pcc-worker.feature queue on the Mini.
    # "piirrä kolme pientä siiliä syömässä mustikoita"
    #   word list today : "kolme pientä hedgehog syömässä blueberry"
    #   PCC             : "three small hedgehogs eating blueberries"
    #   on-device model : "Draw three small foxes eating blueberries"   (wrong animal)
    # "piirrä paloauto ja iloinen koira kuskina"
    #   word list today : "paloauto and happy dog kuskina"
    #   PCC             : "a fire truck with a happy dog driving"
    # PCC: 7 of 8 right ("Kiira kettu lumessa" became "Kiira the fox in the snow"; drop the misheard first word before asking).
    # On-device model on the Mini: 5 of 8 (foxes for hedgehogs, an invented Finnish flag, "where are my socks" drawn).
    # PCC answers in 0-2 s, but needs macOS 27 + Terminal.app, so only the Mini: the laptop (macOS 15) needs a fast
    # link to it (Syncthing took 5 min 19 s) and a worker that is already open (a cold start costs several seconds).
    # Shapes, colours and flags stay local and instant. The child's words would go to Apple's servers: Esa decides.
    # PCC writes text only; the picture itself still comes from Image Playground.
