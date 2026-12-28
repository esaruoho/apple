---
description: SayTV — say a word (English or Finnish), the Mac and any Apple TV draw it; `saytv go` puts it on the TV over AirPlay
---
# SayTV

Say "circle" and a circle appears; "punainen tähti" a red star; "suomi" the Finnish flag.
`saytv go` puts it on the Apple TV. App and scripts in `saytv/`, command [`bin/saytv`](../../bin/saytv).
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
- **Opened in the background (`open -g`) a SwiftUI app gets no window**, so anything started in `.onAppear` never starts. Start it in the App's `init`.
- **One recognition at a time also means in time**: start the next one before the last has closed and it comes back empty at once. Wait for `task.state == .completed`.
- **A fixed "silence means the sentence ended" is wrong in a room with sound**: end on "the words stopped changing", and give an unfinished sentence ("draw a …") longer.
- **`ImageCreator` only draws while the app is in front**, takes English only, and needs about 4 s here.
- **Test voices and the user speaking at once** make every measurement meaningless: read `saytv log` instead.
