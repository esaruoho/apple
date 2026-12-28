# saytv: session

## How to get back
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/58a66dae-5774-4877-9f3f-0456f6f6072c.jsonl
- Session ID: `58a66dae-5774-4877-9f3f-0456f6f6072c`
- Resume: `claude --resume 58a66dae-5774-4877-9f3f-0456f6f6072c`
- Built 2026-12-28, about 12:17 to 12:30 EET.
- Card: [saytv.feature](saytv.feature)

## What was asked
Esa (dictated): "I want to be able to press button to start up the Apple TV in this room in the living room of my
home and then I'll be able to say a word such as a circle and onto the app running on the Apple TV, you can get a
circle showing".

## What was found
- "Living Room AppleTV" answers on the network (AirPlay), but it is not paired with Xcode on this Mac, so nothing
  could be installed or launched on it in this session.
- The tvOS SDK is installed. It has no Speech framework: a TV app cannot listen. The Mac listens instead
  (existing `host/host-listen`) and sends the text to the app.
- `shared/SupportHelp.swift` did not compile for tvOS (`Commands` is unavailable); `AppHelpCommand` is now
  inside `#if !os(tvOS)`.
- `dns-sd` loses its output when writing to a pipe; `bin/saytv` gives it a pseudo-terminal.
- An ad-hoc signed Mac .app that advertises Bonjour triggers the macOS "find devices on local networks" prompt
  and does not advertise until it is allowed. A command-line binary does not.

## What was decided
- One HTTP GET carries the word (`/say?text=`), so anything can send it: the Mac command, a Shortcut, Siri.
- The app decides what the words mean; senders pass text through.
- The same Swift files build the tvOS app and a Mac preview window, so the picture can be checked without the TV.

## RESULT
- Files: saytv/ (SayTVCore, SayTVServer, SayTVView, SayTVApp, saytv-tests, Info.plist, SayTV.xcodeproj, build.sh,
  README.md), bin/saytv, commands/saytv.md, shared/SupportHelp.swift, wiki/entities/saytv.md,
  wiki/devices/AppleTV.md, .gitignore.
- direct-push, no PR. Commits: `git log -- features/saytv.feature`.
- Not done: nothing has run on the real Apple TV yet (pairing is a step at the TV).
