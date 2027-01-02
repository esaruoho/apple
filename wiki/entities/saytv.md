---
description: SayTV — say a word (English or Finnish), the Mac and any Apple TV draw it; `saytv go` puts it on the TV over AirPlay
---
# SayTV

Say "circle" and a circle appears; "punainen tähti" a red star; "suomi" the Finnish flag.
`saytv` opens it on the Mac, `saytv go` puts it on the Apple TV, `saytv --help` lists the rest. App and scripts in `saytv/`, command [`bin/saytv`](../../bin/saytv).
Card: [`features/saytv.feature`](../../features/saytv.feature). How to use: [`saytv/README.md`](../../saytv/README.md).

## Shape of it

- **The Mac listens and draws** (`SayTV.app`, on-device speech through `shared/Dictation.swift`).
  An Apple TV app cannot: the tvOS SDK has no Speech framework and apps get no microphone.
- **AirPlay carries the picture.** `saytv go` presses Screen Mirroring in Control Centre
  (`saytv/airplay.applescript`), the app turns the mirror into a separate display and goes full
  screen on it. Nothing is installed on the TV, so any Apple TV on any network works, and
  connecting wakes the TV.
- **The app owns the vocabulary** (`SayTVCore.swift`): shapes, colours, flags, in English and Finnish.
  Senders pass whole transcripts; the last meaningful word wins.
- **Boards** (`SayTVDecks.swift`): "boards zirbes gravity" / "taulut …" presents a folder of whiteboard
  pictures from the archive, page by page ("next", "takaisin"). Name matching is `SayDeck` in `SayTVCore.swift`.
- **8-bit rooms** (`SayTVEightBit` in `SayTVDecks.swift`, words in `SayEightBit`): "8 bit keelynet" shows the
  `*.8bit.png` rooms `convey 8bit` has made anywhere under `~/work`; "make an 8 bit of rain" runs
  `convey 8bit "<topic>" --out … --no-open` through a login shell and shows the result.
- **Zoom** (`SayTVZoom.swift`, words in `SayZoom`): drag across a part of a board, say "zoom": Vision reads
  the marked part, then related board sets (`SayTVDecks.related`) and Xanadu passages
  (`xanadu_mcp.py --call ask`) are shown beside it. A number opens a found set, "back" returns.
- **Programmes** (`SayTVProgramme.swift`, words in `SayProgramme`): a text file of lines you could say, in
  `~/Library/Application Support/SayTV/programmes/`. "programme demo" starts it, "next" / "back" walk it,
  "add this to programme demo" appends what is on screen.
- **The story** (`SayTVStory.swift`): say "earth" / "maapallo" and the window plays "This is planet
  Earth", a three.js page in `saytv/stories/earth/` (not in git), in a web view. Scene words
  (`SayStory` in `SayTVCore.swift`) jump to scenes; the page shows the word that opens the next one.
- **One HTTP port, 8765**: `/say?text=`, `/state`, `/status`, `/lang?set=fi`, `/screen`. On the Mac
  it is loopback only.
- **Second route:** the same files build a tvOS app that takes words over the network. It needs
  the TV paired with Xcode once, per TV.

## Things that cost a wrong turn

- **No API starts AirPlay screen mirroring.** Control Centre scripting is the way. Find controls by
  `AXIdentifier` (`com.apple.menuextra.controlcenter`, `controlcenter-screen-mirroring`,
  `screen-mirroring-device-AirPlay:<uuid>`), never by label: the label changes with language and
  with state ("Control Centre, Microphone is in use").
- **`action` is a System Events class.** A variable with that name inside `tell process` makes every
  `if action is "…"` false. A debugging run connected to the TV because of it.
- **`entire contents` is empty on the Control Centre panel.** Walk `UI elements` level by level.
- **A closing panel still counts as a window**, then vanishes. Look, and reopen if it is gone.
- **The device checkbox has no readable name.** Names for `saytv tvs` come from Bonjour (`_airplay._tcp`).
- **AirPlay arrives as a mirror.** `CGConfigureDisplayMirrorOfDisplay(config, id, kCGNullDirectDisplay)`
  makes it a separate display, with no UI.
- **Two on-device recognitions at once silence each other** (kAFAssistantErrorDomain 1101 / 1110),
  whether they share a microphone tap or not. One language at a time.
- **The English recogniser writes "Finnish" as "finish".** Both are switch words.
- **An AVAudioEngine kept across an audio-device change crashes the app** when the tap is reinstalled (AirPlay connecting changes the devices; the exception is Objective-C, uncatchable in Swift). `shared/Dictation.swift` now makes a fresh engine on every start and refuses a 0 Hz input.
- `dns-sd` buffers its output to a pipe and never exits: give it a pseudo-terminal, then SIGTERM.
- A Mac **.app** that advertises Bonjour raises the local-network prompt; loopback-only does not.
- `Commands` does not exist on tvOS: `AppHelpCommand` in `shared/SupportHelp.swift` is `#if !os(tvOS)`.
- A development certificate's team is its **OU**, not the code in brackets after the name.

Related: [AppleTV](../devices/AppleTV.md).
- **A web view will not load JavaScript modules from files.** Serve the page through a `WKURLSchemeHandler` (`saytv-story://earth/…`).
- **A web page loaded before its view has a size keeps the wrong size**: no `resize` event arrived in the SwiftUI-hosted web view, so the page drew tiny and blocky. The page now compares the canvas size every frame.
- **"next" on a growing partial transcript advances once per partial.** Relative words are applied once per finished sentence (`SayState.applyOnce`); scene names are safe to apply again and again.
- **"Under 15 ms means fast" never holds on a 60 Hz screen** (16.7 ms frames): a page that lowers its quality must judge recovery against the screen it is on.
- **Opened in the background (`open -g`) a SwiftUI app gets no window**, so anything started in `.onAppear` never starts. Start it in the App's `init`.
- **One recognition at a time also means in time**: start the next one before the last has closed and it comes back empty at once. Wait for `task.state == .completed`.
- **A fixed "silence means the sentence ended" is wrong in a room with sound**: end on "the words stopped changing", and give an unfinished sentence ("draw a …") longer.
- **`ImageCreator` only draws while the app is in front**, takes English only, and needs about 4 s here.
- **Test voices and the user speaking at once** make every measurement meaningless: read `saytv log` instead.
