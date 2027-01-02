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
  Scenario: `saytv` on its own opens SayTV.app on the Mac; `saytv --help` lists every command
    # bin/saytv main(): no arguments → open_app(); -h/--help → the usage text
    # 2027-01-02: closed → running in 2.3 s; already open → frontmost within 1 s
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
  @built @sim-verified
  Scenario: say "earth" and the window plays the story "This is planet Earth"; scene words steer it
    # SayStory + SayState.scene/applyOnce in saytv/SayTVCore.swift; saytv/SayTVStory.swift (web view, saytv-story:// scheme);
    # StoryLayer in SayTVView.swift; the page is saytv/stories/earth (not in git; build.sh copies stories/ into the app).
    # 2026-12-31: words sent through /say and /type ("earth", "sade", "salama", "pisara", "Suomi", "next", "back",
    # "swirl", "red star") landed on the right scene or left the story; the web view and the real window were looked at.
    Then "rain" / "sade" opens the rain scene, "pisara" the falling drop, "Suomi" the Finland scene while the story is on
    And "next" / "takaisin" move one scene per sentence, and "swirl" / "pyörre" in the last scene stirs the glass
    And "draw a cloud" is still a generated picture, and "red star" or "clear" leaves the story
  @built @sim-verified
  Scenario: SayTV presents the whiteboards: "boards zirbes gravity", then "next" / "takaisin"
    # SayDeck (open words, name matching) + SayState.deck/slide in saytv/SayTVCore.swift; saytv/SayTVDecks.swift
    # (roots, DeckLayer); openDeck + /say and /decks routes in SayTVMac.swift.
    # 2026-12-31: "boards zirbes gravity" over /say opened the 5-picture set, "next" showed board 2 (seen in the
    # window); a typed Finnish "taulut schauberger vesi" opened a Schauberger set; a nonsense name opened nothing.
    Then a set is any folder of pictures in the archive's boards, this repo's whiteboards, or a folder listed in decks.txt
    And a deck name is never read as shape or story words, and a shape, a story word or "clear" closes the deck
  @built @untested
  Scenario: a board set is opened by a spoken name (rare names are hard for the recogniser; only typed and sent so far)
  @built
  Scenario: SayTV shows the 8-bit rooms convey has made: "8 bit keelynet", or "8 bit" for all of them
    # saytv/SayTVCore.swift (SayEightBit), saytv/SayTVDecks.swift (SayTVEightBit), saytv/SayTVMac.swift (eightBit)
    # 2027-01-01: "8-bit faraday", "show me the eight bit room about keelynet" and "eight bit" + "next" over /say
    # opened the right rooms (9 found under ~/work); the KeelyNET room was looked at in a window snapshot.
    Given convey 8bit saves each room as <name>.8bit.png beside what it drew from
    Then SayTV finds them under ~/work in the background and keeps the list in SayTV/8bit-index.txt
    And "a bit of rain" is not an 8-bit request, and "8 bit rain" is not the rain scene
  @built
  Scenario: "make an 8 bit of rain falling on earth" has convey 8bit draw a new room and shows it
    # 2027-01-01: sent over /say; convey drew the room in 29 s and it replaced the wait on screen (snapshot looked at).
    Then the room is kept in ~/Library/Application Support/SayTV/8bit/ and found again by name
    And nothing is sent to Gemini unless "make" / "new" / "tee" / "uusi" is said
  @built @untested
  Scenario: 8-bit rooms are asked for by a real voice ("8-bit" as the recogniser writes it was only typed and sent)
  @built
  Scenario: zoom: mark a part of a board and get more about it (other boards, and passages from the Xanadu archive)
    # saytv/SayTVCore.swift (SayZoom), saytv/SayTVZoom.swift, saytv/SayTVDecks.swift (DeckLayer drag, related), saytv/SayTVMac.swift (zoom)
    # 2027-01-01: on board 1 of zirbes-gravity the Lloyd Zirbes quote was marked over /select and "zoom" sent. Vision read the
    # quote; five board sets came back (first: zirbes-theory-of-falling-bodies) and Xanadu passages from Jefimenko, Tewari,
    # Maxwell and Williams. "one" opened the first set, "back" returned. Seen in window snapshots.
    Given a board or an 8-bit room is on the screen and a part of it is marked by dragging
    When "zoom" / "lähennä" is said, or the gold button is pressed
    Then the marked part is shown large, with board sets that share its rarer words and the nearest Xanadu passages
    And a number opens a found set, "back" or "zoom out" returns, and "zoom into lloyd zirbes" asks with words instead
  @built
  Scenario: a found quote opens whole: its page, its sources, its neighbours (Xanadu passage + look)
    # saytv/SayTVZoom.swift (passage, PassageLayer), saytv/SayTVMac.swift (openPassage)
    # 2027-01-01: "quote one" opened Jefimenko-232 with the text around it, two files it stands in, and ledger place
    # 233 of 722; → went on to Jefimenko-233; "back" returned to the list. Seen in real window captures.
    Given the zoom list shows quotes, each in full
    When one is clicked, or "quote one" is said
    Then its words stand white in the page around them, with source, the files they stand in, and similar wording elsewhere
    And → ← or "next" / "previous" go through the found quotes, ↑ ↓ walk that person's ledger, esc returns to the list, esc again to the board
    And on the list the marked part and the other boards are on the left, so the quotes have the whole right side (Esa, 2027-01-01)
    And LaTeX in the page is shown as readable signs (shared/MarkdownAttributed.swift)
  @built
  Scenario: the globe in the story turns when it is dragged, and the typing line keeps the keyboard
    # saytv/stories/earth/js/earth.js (steer), js/main.js (pointer drag), saytv/SayTVStory.swift (StoryWebView)
    # 2027-01-01: a drag sent to the page as pointer events turned the globe (before / after captures looked at).
    # A real mouse drag in the window, and typing while the story is on, were not tried.
  @built
  Scenario: zoom shows the quotes one at a time, large, and Gemini can choose them in context
    # saytv/SayTVZoom.swift (ZoomLayer, gemini), saytv/zoom_gemini.py, saytv/SayTVMac.swift (zoomStep, askGemini)
    # 2027-01-01: Esa: "i should be shown the quotes directly, in large screen, so i can read them myself, and then continue
    # onwards. what would it take to shoot gemini api at this to get the results based on the context". Seen in a real window
    # capture: one quote large, stepper 1 / 2, Gemini's sentence on the marked part and its line under the quote.
    Then → ← / "next" / "previous" / "quote three" step through the quotes, ↩ or a click opens the page around one
    And "ask gemini" sends the marked picture, its words and the candidate passages to Gemini, only when asked
    And the quotations always come from Xanadu word for word; Gemini only chooses, orders and says why, without labelling the claim
    And maths in a quote is readable (f₀, c²): shared/MarkdownAttributed.swift learned subscripts and superscripts
  @built
  Scenario: SayTV records the branches and hands opened pages to Xanadu
    # saytv/SayTVTrail.swift, saytv/trail_xanadu.py, saytv/SayTVMac.swift (stepBoards/stepZoom/stepPassage, keepInXanadu)
    # 2027-01-01: Esa: "what i want is for saytv to be recording these branches, i.e., went from this image, to this
    # segment, to this quote, to this area - that way we can xanadu-benefit this. can we feed it into xanaduspace then".
    # Tried with real key events: boards zirbes → marked part → two quotes → page Maxwell-2815 → related boards.
    # `saytv trail` printed the tree; Xanadu's lists.jsonl got the trail step and the remark, and passage() shows the remark.
    Then every step is a line in the day's file with the step it came from, and `saytv trail` prints the tree
    And a page opened joins the Xanadu trail "SayTV · <starting board set>" with a remark on the board and marked words that led to it
    And nothing leaves this Mac, and the same step or remark is not written twice
  @built
  Scenario: → and ← turn the page wherever "next" and "back" would; esc closes what is on top
    # saytv/SayTVMac.swift (watchKeys). 2027-01-01: checked through /key (same code path); the keys themselves were not pressed.
  @built @untested
  Scenario: the part is marked by a real drag of the mouse (the frame was only set over /select), and "zoom" by a real voice
  @built
  Scenario: a programme is a saved running order of boards, 8-bit rooms, story scenes, pictures and shapes
    # saytv/SayTVCore.swift (SayProgramme), saytv/SayTVProgramme.swift, saytv/SayTVMac.swift (programmeHears, step, currentLine)
    # 2027-01-01: over /say, "add this to programme demo" after earth, a board set, an 8-bit room and a red star wrote
    # four lines; "programme demo" then walked them with next / back, the five boards turning their own pages in between.
    Given a text file in ~/Library/Application Support/SayTV/programmes, one line per step, each something you could say
    When "programme demo" is said
    Then "next" and "back" walk the steps, a set of boards turns its own pages first, and the corner shows "demo 2 / 4"
    And "add this to programme demo" puts what is on screen at the end of it, and "clear" ends the programme
  @built @untested
  Scenario: a programme is started, walked and added to by a real voice (only sent as words so far)
  @built @untested
  Scenario: the story is steered by a real voice, and plays smoothly on an Apple TV over AirPlay
    # the same listening path as shapes, but no word was spoken to it and no TV was connected during the build
  @todo
  Scenario: the story's captions in Finnish (only the "say this word" prompts are bilingual)
  @todo
  Scenario: scrolling the story by hand tells SayTV which scene is on (now "next" counts from the last spoken scene)
  @todo
  Scenario: a generated picture also reaches the SayTV app on an Apple TV (only its words are sent)
  @todo
  Scenario: `saytv go <name>` picks one of several Apple TVs (Control Centre exposes no readable name; first one is taken)
  @todo
  Scenario: a hardware button (Loupedeck / Stream Deck) runs `saytv go`
  @built @hw-verified
  Scenario: SayTV learns the Finnish it does not know, from Apple PCC on the Mini
    # SayTVLearning.swift (SayTVMemory, SayTVTeacher) → ssh → bin/saytv-understand → bin/pcc-brain → convey/bin/pcc-worker
    # Esa 2026-12-30: "if there is an error, it is logged so that we can fix it up and make it better next time.
    # Ie make it selforganizing and selfimproving"; and "Sentences go to Apple. No problem."
    # Only Finnish picture sentences with a word SayTV lacks are sent; shapes, flags and known words stay on the Mac.
    Given "kaksi pupua pomppimassa trampoliinilla" has three words it does not know
    Then it asks PCC, draws "two bunnies bouncing on a trampoline", and keeps the sentence and the words
    And the words then work elsewhere: "kolme kissaa pomppimassa trampoliinilla" was read without asking
    # 2026-12-30, typed: answer in 2 s (4 s when the PCC window is closed). Not yet tried by voice.
  @built @hw-verified
  Scenario: an error is written down, and mends itself when it can
    # 2026-12-30: with the Mini made unreachable, "kolme pientä siiliä syömässä mustikoita" became "kolme pientä
    # hedgehog syömässä blueberry" and the generator refused it (creationFailed). Logged: unknown-words,
    # pcc-no-answer, picture-failed. After a normal restart SayTV asked again by itself, and the same sentence drew.
    # Retry: at start and every 30 min, 3 tries, then `saytv learn` lists it under "Needs you".
  @built @hw-verified
  Scenario: `saytv learn` shows what it learned and what went wrong; `saytv fix "x" = "y"` settles it; `saytv forget x`
    # a person's fix always wins over a learned answer. Files: ~/Library/Application Support/SayTV/ (learned.json, misses.jsonl ≤ 500 lines)
  @built @sim-verified
  Scenario: a misheard "piirrä" is learned when you say the sentence again properly within 30 s
    # SayTVMemory.notUnderstood / drew; saytv-tests.swift. Only sentences starting almost like "piirrä" or "draw"
    # are noted; other talk in the room is not written down.
  @built @untested
  Scenario: an answer that comes after 4 s redraws the picture if it is still on the screen
  @todo
  Scenario: learned word endings ("kissaa" after "kolme" gives "three cat"): words are swapped one by one, without grammar
  @built @untested
  Scenario: SayTV on the iPhone, as a Shortcut that asks PCC by itself (no Mac, no Mini)
    # bin/build-saytv-iphone-shortcut.py → shortcuts/iphone/SayTV.shortcut (git-ignored; signed on the Mini, macOS 27)
    # Suomi / English? → Dictate Text → Use Model (Private Cloud Compute) → Create Image → Quick Look
    # Verified 2026-12-31: it signs; the same question answered 3 of 3 sentences right on PCC on the Mini.
    # Verified on the phone: importing it. Not yet seen: a finished picture from a spoken sentence.
    # 2026-12-31 on the iPhone (iOS 27): the import PREVIEW shows Create Image as "Unknown Action". Ignore it: tap Add Shortcut,
    # and the editor shows all four steps properly (Esa's screenshot, 14.12). App name is stored as "Playground", as the phone does.
    # Esa, 2026-12-31: "i say Blueberry strawberry raspberry and it thinks it is rosberg": dictation was fixed to Finnish.
    # Now it asks Suomi or English first. New question tested as text on PCC: 5 of 6 right; "blueberry strawberry rosberg"
    # still gave "a rose", so the cure is hearing it in the right language, not repairing it. The menu is not yet tried on the phone.
    # It does not learn and does not share learned.json with the Mac.
  @todo
  Scenario: a real SayTV iPhone app over TestFlight
    # Blocked: the team is a free Personal Team; TestFlight needs the paid Apple Developer Program.
    # There is also no iOS target yet: hearing, drawing and learning are macOS-only code.

  @built @untested
  Scenario: one trail with the desk
    Esa: "I'd next give both one shared trail, so a thought begun at the TV continues at your desk"
    Given the graph page (convey present --graph) writes its steps in SayTV's file of the day
    Then each step takes its number while the file is locked, and both programs can write at once
    And "go on from the desk" or "jatka pöydältä" opens the page or the boards last open there
    And the remark in Xanadu then says the page came from the desk, not from a board
    # cite: saytv/SayTVTrail.swift:add · desk · saytv/SayTVMac.swift:goOnFromDesk · saytv/SayTVCore.swift:SayZoom.desk
    # tested: the words, 400 steps from two writers at once, the build. Not yet seen on the television.
