# Report card: SayTV: say a word, the Apple TV draws it (2026-12-28)
# Session: features/saytv.session.md
# Innards: saytv/ (tvOS app + Mac preview), bin/saytv (Mac command)
Feature: Press a button, say "circle", a circle appears on the living-room Apple TV
  @built @sim-verified
  Scenario: spoken text becomes a picture
    # saytv/SayTVCore.swift SayState.apply; saytv/saytv-tests.swift (run first by saytv/build.sh)
    Given the words "a circle"
    Then the screen shows a circle; "blue star" a blue star; "clear" nothing; unknown words change nothing
    And in a growing transcript the last shape word wins
  @built @sim-verified
  Scenario: the app takes the word over the network
    # saytv/SayTVServer.swift (NWListener, port 8765); SayHTTP in SayTVCore.swift
    When `saytv --preview blue star` is sent to SayTVPreview.app on the Mac
    Then GET /state answers {"shape":"star","color":"blue"}
  @built @sim-verified
  Scenario: the picture is one big shape on black, dark, at 1920x1080
    # saytv/SayTVView.swift; checked by eye on SayTVPreview --render frames (circle, empty, help)
  @built @sim-verified
  Scenario: the tvOS app compiles
    # saytv/SayTV.xcodeproj; `saytv/build.sh --tv` → BUILD SUCCEEDED, arm64 appletvos, unsigned
  @built @sim-verified
  Scenario: the Mac finds the app by Bonjour (_saytv._tcp)
    # bin/saytv discover(); verified against a command-line advertiser, not yet against the TV
  @built @sim-verified
  Scenario: Help shows the shared donation list at TV size
    # SayTVHelp in SayTVView.swift reads SupportLinks from shared/SupportHelp.swift; Mac preview uses AppHelpView
  @built @untested
  Scenario: `saytv listen` hears the word on the Mac microphone
    # bin/saytv listen → host/host-listen (existing on-device recogniser); not run in the build session
  @built @untested
  Scenario: `saytv on` opens the app on the Apple TV (devicectl process launch)
    # needs the Apple TV paired with Xcode; whether launch also wakes a sleeping TV is unknown
  @built @untested
  Scenario: `saytv install` signs and installs on the Apple TV
    # saytv/build.sh --install; team X5RGX55QYU, automatic signing
  @todo
  Scenario: a hardware button (Loupedeck / Stream Deck) runs `saytv go`
  @todo
  Scenario: "Hey Siri, circle" from iPhone or HomePod (a Shortcut that opens http://<tv>:8765/say?text=circle)
