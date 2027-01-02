# saytv: session

## How to get back
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/58a66dae-5774-4877-9f3f-0456f6f6072c.jsonl
- Session ID: `58a66dae-5774-4877-9f3f-0456f6f6072c`
- Resume: `claude --resume 58a66dae-5774-4877-9f3f-0456f6f6072c`
- Built 2026-12-28, about 12:17 to 13:00 EET.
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

## Second round, same session
Esa: "no, you need to run this so that it just works. and it needs to be able to run when i am on another
network with another appletv." Then, while it was being built: "does the preview window now work on the macOS
too, where i can have an empty window, i say something, and it appears on the screen", "make it also work in
finnish", "you keep saying 'englanti' - that should show the flags that are related to these names", "why doesn't
it show the text under the object at the highest width possible", "why can't we just have it directly be a
canvas on either macOS and AppleTV and show it".

- The route changed to **AirPlay**: the Mac app listens and draws, and its window goes to the Apple TV as a
  separate display. Nothing is installed on the TV, so no pairing and any Apple TV. The tvOS app stays as the
  second route.
- There is no command or API to start Screen Mirroring; `saytv/airplay.applescript` presses it in Control Centre,
  finding controls by identifier. Three traps: a variable called `action` is a System Events class inside the
  tell block (every comparison false: a "dump" run connected instead); `entire contents` returns nothing on that
  panel (walk `UI elements` by hand); a panel still closing counts as a window and then vanishes (retry).
- AirPlay connects as a mirror. `CGConfigureDisplayMirrorOfDisplay(…, kCGNullDirectDisplay)` turns it into a
  separate display from inside the app.
- Two on-device speech recognitions at once silence each other, with one microphone tap or two. So: one
  language at a time, switched by voice or `saytv lang`.
- The Mac app listens on loopback only and does not advertise, so it raises no local-network prompt.
- The tvOS project's team was wrong (the certificate's name suffix, not its team): now 4V23QQYP9T.

## Third round, same session (2026-12-28, at the workspace)
Asked: make it beautiful; make the Mac canvas itself work, with generated pictures; "suomi"/"Finnish"
sometimes did nothing, sometimes fast, sometimes slow: make it fast and proper.
- The slowness was the listener: it stopped and started a recognition per sentence, in one language.
  Now `shared/ContinuousDictation.swift` keeps one microphone engine running and replays a sentence
  it did not understand through the other language.
- The new build first opened with no window and no listening when started in the background: listening
  now starts with the app, and `saytv` opens it in front.
- `saytv log` was added to see what it hears. It showed Esa's own live attempts: slow speech was cut
  into pieces after 0.6 s, a 2 s cut-in lost words, "piirrä" came out as "Kiira". All three changed;
  those last changes are tested as logic only.
- Pictures: ImageCreator works inside the app (about 4 s), refuses Finnish, so Finnish picture words
  are swapped for English from a word list.
- "off"/"pois" no longer clear the screen (ordinary talk wiped it).

- Later the same day: typing was asked for (a line at the bottom of the window), and a six-year-old
  asked for "sininen ja punainen kolmio" and "lila kolmio" and got neither: shapes now take two
  colours, and "lila" and more Finnish colour words are known.

## RESULT
- Files: saytv/ (SayTVCore, SayTVServer, SayTVView, SayTVApp, saytv-tests, airplay.applescript, Info.plist,
  SayTV.xcodeproj, build.sh, README.md), bin/saytv, commands/saytv.md, shared/SupportHelp.swift,
  shared/Dictation.swift, shared/ContinuousDictation.swift, saytv/SayTVModel.swift, saytv/SayTVMac.swift,
  wiki/entities/saytv.md, wiki/devices/AppleTV.md, .gitignore.
- direct-push, no PR. Commits: `git log -- features/saytv.feature`.
- Verified on the real Apple TV through AirPlay. The tvOS app has still not run on a TV.

## 2026-12-30: it learns
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-convey/56b72b18-3a50-4a11-a42a-be721cab7668.jsonl
- Resume: `claude --resume 56b72b18-3a50-4a11-a42a-be721cab7668`
- Esa: "Can SayTv benefit from PCC??????", then "if there is an error, it is logged so thay we can fix it up and make
  it better next time. Ie make it selforganizing and selfimproving", then "Sentences go to Apple. No problem."
- Built: `saytv/SayTVLearning.swift`, `bin/saytv-understand`, `saytv learn|fix|forget`. Commit c287c6c8, direct push, no PR.
  The PCC queue was sped up for it (`bin/pcc-brain`; convey df36b0637).

## 2026-12-31: on the iPhone
- Same transcript and resume line as 2026-12-30.
- Esa: "Can u TestFlight this to this iPhone so i can try SayTV with PCC"
- TestFlight is not possible on the free Personal Team, so the iPhone got a Shortcut that uses PCC directly.
- Files: `bin/build-saytv-iphone-shortcut.py`, readme, card. Direct push, no PR. Not yet run on the phone.
- Tried on the phone the same day. Esa: "But i say Blueberry strawberry raspberry and it thinks it is rosberg".
  Dictation was Finnish only; the shortcut now asks Suomi or English first.

## 2026-12-31: the story
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/f3796ad5-4c12-460d-b70e-5398c2166aaa.jsonl
- Resume: `claude --resume f3796ad5-4c12-460d-b70e-5398c2166aaa`
- Esa, after a three.js visual story about planet Earth was made (rain, lightning, Finland's measurements, Sulin,
  a raindrop that swirls around itself, a stirred glass): "okay.. so the visual story that's been made.. let's
  consider the SayTV app." Claude proposed the story as a voice-driven mode and asked; Esa: "yeah i'm wondering
  what stopped you from doing that, please".
- Built: `saytv/SayTVStory.swift`, `SayStory` and `SayState.scene` / `applyOnce` in `SayTVCore.swift`, the story
  layer in `SayTVView.swift`, tests, `build.sh` copies `stories/`. The page got `window.story` and a `?tv` mode.
- Found on the way: the page drew tiny in the web view (no resize event), and its quality never recovered on a
  60 Hz screen. Both fixed in the page.
- Checked by sending words over HTTP and looking at the window. Not spoken to, not tried on a TV.
- Files: saytv/SayTVStory.swift, SayTVCore.swift, SayTVModel.swift, SayTVMac.swift, SayTVView.swift,
  saytv-tests.swift, build.sh, README.md, bin/saytv, wiki/entities/saytv.md, .gitignore. Direct push, no PR.

## 2026-12-31, later: boards
- Same transcript and resume line as "the story" above.
- Esa: "we have a 8bit system, we have a whiteboard system. we have whiteboards. we have 8bits. why does saytv..
  why isn't it keynote^keynote ?"
- Built: `saytv/SayTVDecks.swift`, `SayDeck` + `SayState.deck` in `SayTVCore.swift`, tests, readme, card.
  Board sets open by name and turn by voice. 8-bit rooms: not wired, no folder of them was found.
- Checked over HTTP and in the window. Direct push, no PR.

## 2027-01-01: 8-bit rooms
- Same transcript and resume line as "the story" above.
- Claude had reported that 8-bit rooms were not wired in and asked where they are saved. Esa: "Convey 8bit has
  a method for doing it".
- Read `convey 8bit` (convey/actions/generate-8bit-room.py): it saves `<name>.8bit.png` beside its source.
- Built: `SayEightBit` in `SayTVCore.swift`, `SayTVEightBit` in `SayTVDecks.swift`, `eightBit` / `makeRoom` in
  `SayTVMac.swift`, a title per picture in the model and view, tests, readme, wiki, card. `bin/saytv` now says
  what is showing for boards, rooms and the story (it said "nothing").
- Claude's choice, not Esa's: a new room is only drawn when "make" is said, so a misheard name costs nothing.
- Checked over HTTP and in window snapshots, including one real room drawn by convey. Not spoken to.
- Files: saytv/SayTVCore.swift, SayTVDecks.swift, SayTVMac.swift, SayTVModel.swift, SayTVView.swift,
  saytv-tests.swift, README.md, bin/saytv, wiki/entities/saytv.md, features/saytv.feature. Direct push, no PR.

## 2027-01-01, later: programmes
- Same transcript and resume line as "the story" above.
- Claude had listed a saved running order as still not built. Esa: "build the unbuilt".
- Built: `saytv/SayTVProgramme.swift`, `SayProgramme` in `SayTVCore.swift`, `programmeHears` / `step` /
  `currentLine` in `SayTVMac.swift`, a corner badge, `/programmes`, `saytv programmes`, tests, readme, wiki, card.
- Checked over HTTP and in a window snapshot. Not spoken to. A `demo` programme was left in place as an example.
- Files: saytv/SayTVProgramme.swift, SayTVCore.swift, SayTVMac.swift, SayTVModel.swift, SayTVView.swift,
  saytv-tests.swift, build.sh, README.md, bin/saytv, wiki/entities/saytv.md, features/saytv.feature. Direct push, no PR.

## 2027-01-01, evening: zoom
- Same transcript and resume line as "the story" above.
- Esa, on board 1 of zirbes-gravity inside the `best` programme: "now i want to select the lloyd zirbes segment,
  i.e. highlight the area of that image, and then \"zoom into it\". meaning, get more stuff reltaed to that.
  check xanadu mcp for how it's currently going through this archive."
- Read `~/work/xanadu/mentors/xanadu_mcp.py`: its `ask` tool gives the nearest verified passages; `--call` runs it
  from a terminal. SayTV asks it that way.
- Built: `saytv/SayTVZoom.swift`, `SayZoom` in `SayTVCore.swift`, drag-to-mark in `DeckLayer`, `related` / `named`
  in `SayTVDecks.swift`, `zoom` / `zoomHears` / `zoomPick` in `SayTVMac.swift`, `/select` and `/zoom`, tests, docs.
- Checked over HTTP and in window snapshots. The mouse drag itself and the spoken word were not tried.
- Files: saytv/SayTVZoom.swift, SayTVCore.swift, SayTVDecks.swift, SayTVMac.swift, SayTVModel.swift, SayTVView.swift,
  saytv-tests.swift, build.sh, README.md, bin/saytv, wiki/entities/saytv.md, features/saytv.feature. Direct push, no PR.

## 2027-01-01, later in the evening: quotes whole, and arrow keys
- Same transcript and resume line as "the story" above.
- Esa, with a cut-off quote on the zoom list: "this should've been shown properly. why can't i click on a quote to
  see more of it? that's not very xanadu mcp is it. .. also pressing cursor right cursor left should change to the
  next page, ya know?"
- Built: quotes in full and clickable; `PassageLayer` + `SayTVZoom.passage` (Xanadu `passage` and `look` in one
  python run); ledger walking; `watchKeys` (→ ← esc); `/key`, `/passage`. The shared LaTeX converter learned
  `\text{}` and `\tag{}`.
- Checked through the local port and in captures of the real window. Keys, clicks and voice were not pressed or spoken.
- Files: saytv/SayTVZoom.swift, SayTVCore.swift, SayTVMac.swift, SayTVModel.swift, SayTVView.swift, saytv-tests.swift,
  build.sh, README.md, bin/saytv, features/saytv.feature, shared/MarkdownAttributed.swift,
  shared/markdown-attributed-tests.swift. Direct push, no PR.

## 2027-01-01, night: steering the globe
- Same transcript and resume line as "the story" above.
- Esa: "i just said earth. and the page opened. but i wasn't able to steer the earthglobe. why not? it didn't seem
  to find where i was. and the textfield for writing was not autofocused either."
- Cause: the page had no steering at all (only stirring in the last scene), and the web view took the keyboard.
- Built: drag-to-turn in the page (earth.js, main.js), `StoryWebView` that refuses the keyboard, `/storyjs`.
- Files: saytv/SayTVStory.swift, SayTVMac.swift, README.md, features/saytv.feature; the page itself is not in git.

## 2027-01-01, night: quotes large, Gemini in context
- Same transcript and resume line as "the story" above.
- Esa, with raw LaTeX in a quote on the list: "the latex is not formatted. more to the point, i should be shown the
  quotes directly, in large screen, so i can read them myself, and then continue onwards. what would it take to shoot
  gemini api at this to get the results based on the context"
- Built: the zoom screen is now one large quote at a time; `saytv/zoom_gemini.py` (Gemini reads the marked part,
  Xanadu answers its questions, Gemini chooses); LaTeX converted on the list too; the shared converter learned
  subscripts and superscripts.
- Claude's choices: Gemini runs only when asked (it sends the picture and passages to Google), and its prompt
  forbids labelling the claim (its first answer called the board "fringe").
- Files: saytv/SayTVZoom.swift, zoom_gemini.py, SayTVCore.swift, SayTVMac.swift, SayTVModel.swift, saytv-tests.swift,
  build.sh, README.md, bin/saytv, features/saytv.feature, shared/MarkdownAttributed.swift,
  shared/markdown-attributed-tests.swift. Direct push, no PR.

## 2027-01-01, later: zoom fixed after Esa tried it
- Esa: "when i select an area, and say zoom, the whole screen goesdark. then a miniscule image is shown. it's not even
  readable. and then one quote appears and a bunch of others. and since the textfield is highlighte,d i can't press
  right-left to go through the quotes, either. and when i hit a quote, i can't press esc, to get out of it."
- Found: each zoom started the Xanadu script afresh (about ten seconds of dark screen); the marked picture was capped
  at a thumbnail; arrows and esc were given up whenever the typing line held words.
- Fixed: SayTV keeps the Xanadu server running, the marked part is large and there at once, arrows and esc always
  belong to zoom while it is open, a close button is added. Tested with real keyboard events sent to the app
  (CGEvent to its pid): right, right, left, return, right, esc, esc walked quote 3, 2, page, next page, quote, board.
- Files: saytv/SayTVZoom.swift, SayTVMac.swift, SayTVModel.swift, README.md. Direct push, no PR.

## 2027-01-01, evening: related boards, passage boards, the trail
- Esa's words, in order: "when i click on related board, it only shows the one ... and then, after clicking.. guess what.
  esc stops working."; "i should be able to see the whittaker whiteboards that exist related to this segment ... continue
  from here to additional whiteboards"; "the say tv should not be hitting text on top of the whiteboard. this is getting
  to be the best board system i have had"; "what i want is for saytv to be recording these branches ... can we feed it
  into xanaduspace then".
- Found in the key log: a stray space in the typing line made the app give up arrows and esc.
- Built: related sets open one after the other with esc back; whiteboards row on the passage page; board kept clear of
  labels; a name alone opens boards when typed; SayTVTrail + trail_xanadu.py.
- Files: saytv/SayTVTrail.swift, trail_xanadu.py, SayTVMac.swift, SayTVZoom.swift, SayTVDecks.swift, SayTVModel.swift,
  SayTVCore.swift, saytv-tests.swift, build.sh, README.md, bin/saytv, features/saytv.feature. Direct push, no PR.

## 2027-01-02: `saytv` alone opens the app
- Esa: "i wanted to launch saytv.app by just typing saytv on the computer ... make "saytv" actually boot up saytv.app
  but saytv --help would result in the rest of it".
- Built: no arguments opens SayTV.app (or brings it forward); the command list moved to `saytv --help`.
- Tested: started from closed, and again while open (frontmost after 1 s).
- Files: bin/saytv, commands/saytv.md, saytv/README.md, wiki/entities/saytv.md, features/saytv.feature. Direct push, no PR.
