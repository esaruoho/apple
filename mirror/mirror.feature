# Report card — Mirror.app (mirror/Mirror.swift, mirror/build.sh)
Feature: Mirror — a piece of glass showing the live screen behind it

  @built
  Scenario: Floating borderless glass window; only the top grip strip moves it (GripView), so selecting never jitters the window; edges resize
  @built
  Scenario: Shows the region behind it via ScreenCaptureKit, own app excluded (Capture.restart, sourceRect = window frame)
  @built
  Scenario: Follows moves/resizes; switches display when dragged across (Capture.follow)
  @built
  Scenario: F flips into a true mirror; G toggles the sheen; Esc closes; right-click menu
  @built
  Scenario: Shared Help + donate panel (AppHelpView, ⌘?)
  @built
  Scenario: One Live Text overlay per window under the glass (regions(), CGWindowList front-to-back, covered parts cut away), so side-by-side terminals are never merged into one line
  @built
  Scenario: ⌘C copies the REAL text for Terminal (window id) and iTerm2 (best-matching session), aligned to the OCR selection (TerminalText.exact); other apps copy the OCR text
  @built
  Scenario: Select text in what the glass sees (VisionKit ImageAnalysisOverlayView, re-read ~1s while hovering, never while a selection is held; ⌘C copies)
  @built
  Scenario: Signed with the Apple Development identity so the Screen Recording grant survives rebuilds
  @hw-verified
  Scenario: Live image renders after Screen Recording grant (screenshot 2026-12-19)
  @built
  Scenario: Pointer on the glass freezes the picture to one copied frame and reads THAT frame, so highlights sit exactly on the visible text (freezeAndRead); leaving unfreezes, Space re-snaps
  @built @untested
  Scenario: Every finished selection is copied AND recorded through bin/lens (Lens.run "record --stdin"): lens stores it, appends the same clips.md entry (time + owners), writes the vault note; green border flash (rememberSelection)
    # 2026-12-19: Mirror no longer appends clips.md itself and no longer reads Terminal with its own AppleScript.
    # The lens is the one reader (`lens terminal-lines`) and the one record store. Built; the running Mirror
    # instance is the OLD build until it is relaunched.
  @built @untested
  Scenario: Terminal/iTerm2 exact text comes from `lens terminal-lines --owner X --window-id N` (TerminalText.lines → Lens.run)
  @built
  Scenario: Every finished selection stays pinned as a yellow highlight on the snapshot (Vision line boxes + drag start/end, pin()); a new click-drag adds, never erases; Space clears with a fresh snapshot
  @hw-verified
  Scenario: The talk-show answer plays ON the glass (StageLayer: AVPlayerView + caption, follows bin/host /state) — Bearden clip 2/10 playing on the glass (screenshot 2026-12-19)
  @built
  Scenario: Talk-show keys on the glass — Space asks (speech + highlighted text), ⇧←/⇧→ prev/next, ←/→ ±5 s, K play/pause, V hide video, X not this film, R re-snapshot
  @built
  Scenario: Type on the glass — any character opens the ask box, Enter asks (/ask), Esc clears; tools moved to ⌥ (⌥K ⌥V ⌥X ⌥R ⌥F ⌥G) so typing never beeps
  @hw-verified
  Scenario: Live microphone line on the glass (🎙 partial / You: … / Finding the answer…) from bin/host /state — "Listening — talk, or type a question" shown (screenshot 2026-12-19)
  @built
  Scenario: Mirror starts bin/host itself when it isn't running and stops it on quit (HostProcess); Info.plist carries mic + speech usage strings
  @hw-verified
  Scenario: While a clip plays on the glass, what the mic hears is the CLIP — shown as "🔊 heard:" under the video, never added to your question, never auto-asks (Mirror reports playing=1; host routes to heard) — test: pending [] · heard ["OK here we go again"]
  @hw-verified
  Scenario: Karaoke on the glass — the spoken word is lit in the caption (estimated timing), a window of words keeps it visible; caption says on camera / voice-over and N/10 or before/after (screenshot 2026-12-19)
  @hw-verified
  Scenario: An answer keeps playing on through the SAME film (next part starts seamlessly from its start) until you ask again; ⌥C turns it off; ⌥←/⌥→ step back/forward — "bedini, a radiant spike" carried on to "This is your typical monopole motor…" (2026-12-19)
  @built
  Scenario: Nothing jumps — a playing clip is never replaced unless you ask (mic during playback = "heard" for 4 s after); carry-on into the next part is OFF unless ⌥C or whole-film mode
  @hw-verified
  Scenario: Sentence by sentence — starts at a whole sentence, caption shows only the sentence being spoken with the word lit (screenshot 2026-12-19)
  @built
  Scenario: HOLD Space while it plays = extract (held words red, release saves a Reel); TAP Space = ask; ⌥S keep sentence; ⌥I/⌥O from–to; two-finger swipe scratches; ⌥W whole film in order
  @hw-verified
  Scenario: Glass look — frosted ask capsule (click/type/talk; status as placeholder + coloured dot, no emoji, no black slab) and a frosted answer panel; caption white, spoken word underlined; "real words"/"text unverified" badge (screenshot 2026-12-19)
  @built
  Scenario: Enter on the glass (no click into the ask box) sends what you said or typed, same as Enter in the box (keyDown keyCode 36/76)
  @built
  Scenario: Asking (Enter, typed or spoken) fades the playing clip out — picture to 15% and sound to 0 over 0.6 s, then pauses (fadeOutForAsk); the answer fades in over 0.4 s (play)
  @hw-verified
  Scenario: Right sidebar, full height of the glass, shows the WHOLE film transcript (host /transcript, or the playlist's words) as ONE uninterrupted stream of prose (no timestamps, no line breaks; paragraph only at a >4 s pause), select from any word to any word; the spoken line is centred and karaoke'd word by word; click a line to go there (paintLines) — screenshot 2026-12-19 17:47
  @built
  Scenario: host /transcript falls back to ~/work/ray-graph/media/videos/<id>_words.json when a pack has no word-timed transcript
  @built
  Scenario: Select ANY span of the sidebar transcript → ⌥S or right-click "Keep as answer" saves a pick (guest, film, t0–t1 from the lines, words, ask-box text = the idea/question) via host /pick; the sidebar is drawn once per film so selections survive playback
  @built
  Scenario: Every pick is filed AUTOMATICALLY as a ⚠️ row in the person's merlib-dump quote ledger (host pick_to_ledger → ledger-add.py verbatim gate; source = sources/<person>/video/<work>.txt written once; title = the idea; locator = film · mm:ss–mm:ss) — dry-run on a ledger copy gave Claim Bedini-434 (2026-12-19)
  @built
  Scenario: Asking ranks picks FIRST (matching_picks: shared words with text+idea), played from the full film at t0
  @built
  Scenario: Click ANY word in the sidebar → the film starts at THAT word (per-word start times from host /transcript `w` or the playlist words; frame-exact seek); karaoke follows real word times; picks start/end on exact words
  @built
  Scenario: Karaoke never moves the text: one font everywhere; the spoken sentence is tinted, the word yellow + underlined (colour/background/underline only, no weight change)
  @built
  Scenario: Sidebar mouse = the ray-graph editor: click a word plays from it and sets the start point; shift-click selects start→word; drag selects; snapped to whole words; status shows "Selected N words (m:ss–m:ss) — ⌥S keeps it" (WordTextView)
  @built
  Scenario: Autoscroll keeps following during free play; it only holds while the pointer is over the sidebar with text selected (userInSidebar)
  @built
  Scenario: Copy button (doc.on.doc) puts the transcript's file path, then the full transcript, on the clipboard (merlib sources/<person>/video/<work>.txt if present, else ~/Library/Application Support/Mirror/transcripts/)
  @built
  Scenario: Answers that SAY your words come first (stable re-sort over the ranker) — "bedini, a node" → EFTV 7 node passages, not EFTV 37 (2026-12-19)
  @built
  Scenario: Wrong-film guard: an answer's words must be spoken in its own film near t0 (5-word windows, fuzzy across transcriptions); if not, it is moved to the film that says them — EFTV 12 @28:08 → EFTV 7 (PuVeZL63Hvs) @4:03 (verify_place, 2026-12-19)
  @built
  Scenario: If the full film shows no picture within 5 s, Mirror says so and plays the clip from this Mac
  @built
  Scenario: Transcript dock: right sidebar or bottom bar (~800 px / 400 pt tall, full width), ⌥B or the dock button, remembered; window grows to fit
  @hw-verified
  Scenario: Mirror reopens on the answer and second you were at (resumeAnswer/resumeTime) — came back at 8j0GxRM-9V8 56:08 with karaoke following (screenshot 2026-12-19 18:23)
  @built
  Scenario: Editor parity — always-visible blue selection; trim with [ ] (start ±1 word) and { } (end ±1 word); ⌥P plays only the selection; ⌘F find bar inside the transcript
  @built
  Scenario: Header always names the film, its time, answer N/M, your question, and "film corrected" when the wrong-film guard moved it — never cleared during full-film play
  @hw-verified
  Scenario: ASK mode is the default — "mirror mirror on the wall": ONLY the video, the sentence being said under it (word lit), and the ask capsule; no buttons, title, clock or counter; the timeline floats in when the pointer is on the video (keys still work, ←/→ ±5 s) — screenshot 2026-12-19 18:40
  @built
  Scenario: In ask mode an answer plays its passage and STOPS at its end (t1 + 0.6 s), then says ⇧→ next answer · ask again · ⌥E open in the editor
  @built
  Scenario: ⌥E switches to EDITOR mode (full transcript right or bottom, select/trim/preview/keep/find) and back; remembered
  @built
  Scenario: Launch is the MIRROR — glass over the screen, nothing playing; video only when you ask (⌥L resume where you were, ⌥W films in order)
  @built
  Scenario: Select text on the glass, ask (typed or spoken) WITHOUT naming a person → host agent_reply sends selection + question to Claude (claude -p, no tools) and the reply shows on the glass in a frosted panel; Esc closes it. Naming a person ("bedini, …") still gets a filmed answer
  @built
  Scenario: With no video up, a tap of Space on the glass unfreezes, clears highlights and takes a fresh live picture (it no longer asks); Enter asks
  @built
  Scenario: Host finds claude by full path (Mirror starts it without your shell PATH) — the "[Errno 2] No such file 'claude'" reply is gone
  @built
  Scenario: Right-click a selection on the glass → "Ask Claude about this" (sends now) / "Ask Claude a question about this…" (focus the ask box, Enter sends) → host /agent → reply in the frosted panel — host route tested end to end 2026-12-19 (reply about "node")
  @built
  Scenario: Ask Claude = the ARCHIVE Claude — claude -p in ~/work/merlib-dump, free-energy skill, read-only tools (Read, Grep, Glob, Skill), ONE session per topic (--resume); follow-ups typed while the panel is open continue it; ⌥N new topic; the panel shows the whole exchange — tested 2026-12-19: "node" answered from the Bedini whiteboard transcript with citation, follow-up "which EFTV film" answered EFTV 7 in the same session
  @built @hw-verified
  Scenario: Archive Claude's replies render in a web panel (mirror/web/reply.html, offline markdown-it + KaTeX): Markdown, real tables, LaTeX, code; dark — headless render checked 2026-12-19
  @built @hw-verified
  Scenario: Every film moment in a reply is a ▶ link (Claude writes [m:ss](play:id@sec); bare times after a known film id are linked too); clicking plays that film at that second on the glass (host /play, local copy first) and the panel steps aside (⌥R brings it back) — verified: EFTV 7 @2021 lands on the chalkboard "node develops across this coil"
  @built
  Scenario: Archive Claude also reads ~/work/convey-packs (timed clips/words) and is told to take times only from there
  @built @hw-verified
  Scenario: VIEWER mode (⌥V, remembered): only the video player fills the glass — no subtitle, ask capsule, buttons or reply panel; timeline floats in on hover; ⌥V again returns to the mirror; ⌥E goes to the editor — screenshot 2026-12-19
  @built @hw-verified
  Scenario: ⌘C with no text selected copies a PICTURE: the playing film's exact frame at full resolution (1920×1066 EFTV 7 verified 2026-12-19), else what is under the glass (frozen snapshot / live frame); with text selected ⌘C still copies the text
  @untested
  Scenario: Per-window selection alignment and exact terminal copy, hand-tested by Esa

  # 2026-12-19 — Hue on the glass (bin/hue)
  @built @untested
  Scenario: right-click a glass selection ▸ "Hue this — when, who, thread, video"
    Given text selected on the glass
    Then bin/hue --md runs on the selection (zero token)
    And the reply panel shows the lines word for word with a "↳ date · who · [thread](url) · [🎥 video](url)" line under each

  @built @hw-verified
  Scenario: launch never opens a broken/empty video (2026-12-19)
    Given the host still holds a ▶ "play" answer from an earlier session, and viewerMode was saved as on
    When Mirror launches
    Then it shows the glass with only the ask capsule: viewer mode is not restored, and the first poll's leftover answer is ignored

  @built @untested
  Scenario: the answer panel can be resized and copied (2026-12-19)
    Then dragging the grip at the panel's top-left corner resizes it, and the size is remembered (replyW/replyH)
    And the header's "Copy" link puts the whole topic (questions as > quotes, answers as markdown) on the clipboard
    And ⌘C copies text highlighted in the answer panel (GlassView.copy asks the web view for its selection first; glass selection / photo only when the panel has none)

  @built @untested
  Scenario: a frozen glass does not capture (2026-12-21)
    When the glass freezes (hover / ⌥R)
    Then the ScreenCaptureKit stream is stopped (Capture.pause), not left running at 60 fps with frames discarded
    And going live again restarts it; a Space-unfreeze takes its fresh snapshot from the first new frame
