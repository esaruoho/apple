---
name: apple
description: Product Manager of Automation Technologies — the role Apple eliminated, continued as open-source
domain: global
version: 3.5.0
generated: 2026-04-02T00:00:00Z
tags: [applescript, macos, automation, hardware-controllers, finder, system-events, workflow, sdef, scripting-dictionary, sal-soghoian, data-type-chaining, app-intents, shortcuts, url-schemes, painpoints, thought-multiplier, bbs, ray-browser]
triggers:
  keywords:
    primary: [applescript, apple script, osascript, apple]
    secondary: [loupedeck, streamdeck, contour shuttle, macos automation, finder, system events, activate app, bring to front, sal, what would sal do, wwsd, shortcuts, app intents, siri phrases, painpoint]
---

# Apple Skill

> Product Manager of Automation Technologies — the role Apple eliminated in November 2016, continued as open-source. Covers app probes, Siri phrases, Shortcuts actions, URL schemes and scripting dictionaries. The credo lives on: *"The power of the computer should reside in the hands of the one using it."*

## User Context

- **User**: Esa Juhani Ruoho ([@esaruoho](https://github.com/esaruoho)) — software tester, UI enthusiast, amateur scripter, automation/workflow obsessive, and user experience evaluator
- **OS**: macOS Sequoia (Darwin)
- **Hardware controllers**: Loupedeck Live, Contour Shuttle Pro, Stream Deck, and any programmable controller that can trigger shell commands
- **Use case**: Hardware buttons, keyboard shortcuts, Siri, and CLI all trigger AppleScripts via osascript to launch/activate apps, automate workflows, and optimize the workday

## Default tool order (updated 2026-05-22 after Sal's ASObjC pointer)

When a task needs code, pick in this order:

1. **AppleScript + AppleScriptObjective-C (ASObjC)** — `use framework "Foundation"` gives every public Cocoa class from a plain `.applescript` file. No Swift, no compile, runs in `osascript`. This is the default. See [`wiki/concepts/asobjc.md`](wiki/concepts/asobjc.md) for the tier doc; [`wiki/concepts/wwsd-decision-tree.md`](wiki/concepts/wwsd-decision-tree.md) for branching.
2. **Python stdlib** — when no public Cocoa class exists for the domain (verify with `bin/cocoa-class-probe ClassName`), or when stdlib is genuinely cleaner (e.g. plain plist read/write — `NSSavedSearch` doesn't exist as a public class, so `plistlib` wins for Smart Folders).
3. **Swift compile** — only when AS+ASObjC genuinely can't reach (e.g. KVO subclassing for AVFoundation, custom NSWindow subclasses, Carbon hotkeys via menu-bar apps).
4. **Shell** — for orchestration and Apple-shipped CLIs (`mdfind`, `defaults`, `xattr`, etc.). NEVER for third-party CLIs.

**Hard rule:** Before naming any Cocoa class in a proposal, run `bin/cocoa-class-probe NSXxxx`. PUBLIC verdict required. ABSENT means the name is wrong. See project memory `feedback_probe_before_naming_cocoa_classes.md`.

## Apple NLEmbedding & FoundationModels — the on-device intelligence layer (zero-token, zero-cloud)

Two Apple-native models ship in the OS — no download, no key, no network, no token:

- **`NLEmbedding.sentenceEmbedding(for:)`** (macOS 10.15+) → a **512-dim Neural-Engine vector** per string. High cosine ≈ similar meaning. This is how a Mac does "semantic" with no LLM. **Clustering is not a model — it's arithmetic on the vectors** (cosine + leader clustering; no sklearn, no third-party anything). Tools: [`bin/apple-embed`](bin/apple-embed) (stdin lines → `{"t","v":[512]}`), [`bin/apple-semantic-match`](bin/apple-semantic-match), [`bin/apple-cluster-docs`](bin/apple-cluster-docs), [`bin/embed`](bin/embed) (warm the shared `~/.vault-embeds/` cache). Cosine guide: >0.8 strong · 0.6–0.8 maybe · <0.6 noise. It's a *light* model: weak on very short strings → **partition first, then embedding-cluster within the partition; use leader clustering** so single-linkage can't chain everything into one blob.
- **FoundationModels** (the on-device Apple-Intelligence LLM, macOS 26 / Tahoe only) → [`bin/ccfm`](bin/ccfm) locally, or [`bin/fm-submit`](bin/fm-submit) to run it on the **Mini** via Syncthing (`fm-inbox`/`fm-outbox`) from any machine. **It is NON-DETERMINISTIC and rationalises both ways** — a single call is not a judge. **Always majority-vote** (N samples, take the majority, report `5/5` vs `3/5`, flag ties).

**The division of labour:** NLEmbedding = the *scalpel that selects* (cheap, deterministic, instant); FoundationModels = the *pen that decides* (language understanding, stable only in aggregate). Embed-to-narrow, vote-to-judge. Convey's DreamGraph uses exactly this to dedup 11k Renoise-forum requests and judge them against Paketti (`convey graph dedup` / `judge`).

## Boot Protocol

This skill is a thin index. Section bodies live in `wiki/` and are loaded only when relevant.

**Sal-archive refresh** runs only when the user's message mentions Sal, WWSD, archive, transcript, recovery, dashboard, status, or asks "what's left" / "continue" / "boot up Apple skill":

```bash
python3 bin/sal-archive-status.py --write analysis/sal/current-status.md
```

Then read `analysis/sal/current-status.md` and report. **Do not run the refresh for unrelated AppleScript / Loupedeck / image-batch / Finder / Spotlight questions** — it's the wrong dashboard for those.

For everything else, treat this file as a routing table: identify the topic, grep the matching wiki page, answer.

**Tag pipeline + Dock manager (added 2026-05-21):** Two Apple-native control surfaces wired into the skill. When the user says "tag this", "needs-ocr", "send to OCR", "ocr-failed", "Smart Folder", "talkback" → see [`wiki/concepts/finder-tag-pipeline.md`](wiki/concepts/finder-tag-pipeline.md). When the user says "add to Dock", "pin to Dock", "Dock tile" → see [`wiki/concepts/dock-management.md`](wiki/concepts/dock-management.md). Sidebar Favorites **reading** works: [`wiki/concepts/finder-sidebar-reading.md`](wiki/concepts/finder-sidebar-reading.md) has the tested read-only recipe. **Editing** has separate constraints: [`wiki/concepts/finder-sidebar-locked.md`](wiki/concepts/finder-sidebar-locked.md).

**Shipping an app: icon + About/Support/Help (added 2026-08-14):** Two pages that exist because
both were got wrong in a shipped product first. When the user says "app icon", "icon is too large",
"icns", "squircle", "iconutil", "icon looks wrong in the Dock" → see
[`wiki/concepts/macos-app-icon-sizing.md`](wiki/concepts/macos-app-icon-sizing.md): the shape is
**824×824 on a 1024×1024 canvas** (inset `0.098`, corner radius `0.2237` **of the shape**), every size
rendered natively, `lsregister -f` afterwards. When the user says "About box", "About window",
"donate", "support links", "Ko-fi", "Help menu", "the app quits when I click About", "black on grey",
"no menu bar" → see
[`wiki/concepts/macos-about-and-support-window.md`](wiki/concepts/macos-about-and-support-window.md).
Its three load-bearing rules: an `NSAttributedString` with no `.foregroundColor` draws **black**
(unreadable in dark mode); `applicationShouldTerminateAfterLastWindowClosed` **must be `false`**
because AppKit does not count a `.utilityWindow` panel, so the app otherwise quits itself when
About closes; and a `.nonactivatingPanel` has no menu bar in practice, so put the commands on a
`⋯` button and the content view's right-click menu. **An icon that looks too big has TWO causes —
full-bleed artwork AND the About panel drawing it larger than Apple's 64pt.**

**USB + HID devices — "why doesn't my device work on the Mac?" (added 2026-08-14):** When the
user says "USB device", "it doesn't show up", "no driver for this", "jog wheel", "foot pedal",
"game controller", "HID", "Shuttle"/"ShuttlePro", "write a driver for X", or plugs in anything
exotic → two tools, **used in this order**:

1. **[`bin/usbprobe`](bin/usbprobe)** (`list` · `tree` · `watch` · `find <q>` · `doctor`) — is the
   device on the bus **at all**? Python stdlib over `ioreg -a` XML. Answer this first: **absence
   here is not a driver problem.** macOS enumerates devices it has never heard of, so a device
   missing from `usbprobe list` has completed no USB handshake — that is cable/port/device, and no
   amount of code fixes it.
2. **[`bin/hidprobe`](bin/hidprobe)** (`list` · `elements` · `descriptor` · `watch` · `access`) —
   Swift + IOHIDManager. Once it is on the bus, this reads it. **`elements` BEFORE `watch`:** macOS
   already parsed the report descriptor, so it hands you every field with usage, bit size and
   logical range for free — guessing byte offsets from a hex dump is wasted effort. `watch` then
   confirms against physical reality, highlighting changed bytes and printing a before/after bit
   diff that turns a button press into a bit number in one press. It is hotplug-aware, so start it
   *before* plugging in.

**Four traps, each of which cost a wrong answer first:** (1) **`log stream`/`log show` are NOT USB
presence evidence** — at default log level this Mac logs *nothing* on attach; a confirmed replug of
a working mouse produced zero kernel lines. `ioreg` is the detector. (2) **Never parse flat `ioreg`
with awk/grep** — it mispairs `idVendor` with `idProduct` when IOKit emits keys in a different
order; parse the XML (`ioreg -a`). (3) **Interface nodes inherit their parent's `idVendor`/
`idProduct`**, so dedup on `Device Speed` presence or one device counts several times. (4) **Input
Monitoring gates ALL `IOHIDManager` access, not just keyboards**, and the grant follows the *binary*
— iTerm having it does not give your `.app` anything (same shape as the Screen Recording trap).
Reading HID = Input Monitoring; posting `CGEvent`s = **Accessibility**, a second separate grant.
Concepts: [`wiki/concepts/usb-hid-probing.md`](wiki/concepts/usb-hid-probing.md); worked example
(incl. a unit diagnosed dead across three hosts):
[`wiki/entities/contour-shuttlepro.md`](wiki/entities/contour-shuttlepro.md).

**iPhone as a camera / screen on the Mac (added 2026-08-14):** When the user says "iPhone as a
webcam", "iPhone screen on my Mac", "phonemirror"/"iPhonemirror", "record what the phone sees",
"Continuity Camera", "QuickTime won't rotate", or two/three phones side by side → use
[`bin/iphonemirror`](bin/iphonemirror); entity page
[`wiki/entities/iphonemirror.md`](wiki/entities/iphonemirror.md); the diagnosis knowledge is
[`wiki/concepts/iphone-usb-capture-probe.md`](wiki/concepts/iphone-usb-capture-probe.md). **Five
facts that each cost a wrong answer first:** (1) an iOS device is **invisible** to
`AVCaptureDevice` until `kCMIOHardwarePropertyAllowScreenCaptureDevices` is set — four probes
reported "no iPhone" while the phone was working, so never conclude absence from enumeration alone;
(2) that property must be **re-asserted periodically**, because `iOSScreenCaptureAssistant` exits
whenever no screen mirror is in use (e.g. while a Continuity Camera is open) and then every phone
reads as disconnected; (3) devices are **single-client** — one phone gives you mirror *or*
Continuity, never both, and QuickTime holding one hides it from everything; (4) `system_profiler
SPUSBDataType` can return an **entirely empty tree** — use `ioreg -rc IOUSBHostDevice`, and note
`/var/db/lockdown` is `drwx-----x _usbmuxd` so "empty" from a plain `ls` proves nothing; (5) a
phone that appears but won't pair is a **lock-screen race** — grep `iOSScreenCaptureAssistant` and
the `0xe800001a` / `0xe8000016` codes, set Auto-Lock to Never, replug, tap Trust. **Prefer
Continuity on A12+** (clean feed, no chrome, no rotation) and never run orientation heuristics on
it. **Cropping Camera.app's chrome must be GEOMETRY, never luminance** — the subject can itself be
black (a DOS CRT), which defeated four brightness-based attempts.

**Command iPhone apps from the Mac — launch ANY app over USB (added 2026-10-16):** When the user
says "open <app> on my phone", "launch an iPhone app from the Mac", "boot up <app> on the iPhone",
"command the phone", "get the app to the right position", or "run compass on the phone" → use
`xcrun devicectl` (Xcode CoreDevice), documented at
[`wiki/concepts/iphone-app-launch-devicectl.md`](wiki/concepts/iphone-app-launch-devicectl.md). No
jailbreak, no custom app, no URL scheme, **no per-launch permission prompt** (existing USB pairing
suffices). `devicectl list devices` → UUID; `device info apps --include-all-apps` → 186 bundle ids
incl. Apple system apps; `device process launch --device <id> <bundle-id>` foregrounds it;
`process suspend/resume/signal/sendMemoryWarning` control it. **Honest limit:** `launch` reliably
opens the app to its *launch state*; landing on an exact in-app screen ("right position") needs that
app's URL scheme — argv/env are mostly ignored by iOS apps. `bin/compass --open` uses this to boot
Compass. **Launch ≠ capture:** a successful launch does not make the screen readable — screen-OCR is
the separate [`iphone-usb-capture-probe.md`](wiki/concepts/iphone-usb-capture-probe.md) path, and a
live Continuity Camera suppresses the screen-mirror device (single-client).

**AppKit multi-window traps (added 2026-08-14):** Before debugging "the window crashed / ignored my
keystroke / is the wrong size" in any app here → see
[`wiki/concepts/appkit-window-gotchas.md`](wiki/concepts/appkit-window-gotchas.md).
`isReleasedWhenClosed` defaults to **true** and double-releases under ARC (crash is
`objc_release` inside `objc_autoreleasePoolPop`, with none of your code in the trace); a
**borderless window cannot become key**, so every front-window command silently targets the wrong
window after you hide the title bar; never deallocate a controller inside its own
`windowWillClose`; the title bar is not content, so budget it before fitting an aspect ratio, and
tile against `NSScreen.visibleFrame`. Also: **SourceKit reports phantom errors** in any target that
compiles more than one file — `swiftc` is the authority, and such a target needs `@main` +
`-parse-as-library`.

**Spitting Image — talk to the archive's people (added 2026-12-20):** When the user says "Spitting Image", "talk to Bearden/Bedini/Grotz/Mallove/Dale Pond", "ask <person> a question", "ask Aristotle", "talking face" → open `spitting-image/SpittingImage.app` (build: `spitting-image/build.sh --install`). Backend verb `convey spit people|ask|real|face|voice|say`. REAL = their own filmed clips (convey oracle), SYNTH = written from their ledger/transcripts, always labelled, invented quotes lose their quote marks. Add a person: `convey/kb/roster/spitting-image.yaml`. Page: [`wiki/entities/spitting-image.md`](wiki/entities/spitting-image.md).

**Safari power hogs — which tab is eating the battery? (added 2026-11-10):** When the user says "which Safari tab", "power-hungry tab", "Safari is eating CPU/battery", "worst tab", "close the hog" → run [`bin/safari-hogs`](bin/safari-hogs), a plain script with no LLM (`procs` · `tabs [--flat]` · `worst` · `close-worst` · `reset`). Front tabs are matched to their process exactly by a CPU fingerprint. Background tabs are matched by **site** through the WebKit cache partitions each process has open, and get no JavaScript. **Never `do JavaScript` a background tab: it reloads a sleeping tab.** `worst` skips the current tab and the last pick, so repeated presses walk down the list. Details: [`wiki/concepts/safari-tab-power.md`](wiki/concepts/safari-tab-power.md).

**Safari (added 2026-12-26):** ANY Safari request — too many tabs, tab groups, duplicates, AI answers in search tabs, power-hungry tabs, history → read [`safari/SKILL.md`](safari/SKILL.md) first (slash `/safari`). Looking never touches Safari; `--yes` does.

**TUI rulebook (added 2026-12-11):** Before building or changing ANY full-screen terminal program (TUI) → read [`wiki/concepts/tui-rulebook.md`](wiki/concepts/tui-rulebook.md). Build on the shared `bin/_tui2026.py` (colours via its `fg()/bg()`/`curses_theme()`) (iTerm2 24-bit, Terminal.app 256 even if COLORTERM lies); support Terminal.app AND iTerm2; SGR mouse; `stty size </dev/tty`; restore the terminal in `finally`; read once, filter in memory; one soft blink; screenshot in both apps before claiming it works.

**findterm — which open terminal tab mentions X? (added 2026-12-11):** When the user says "findterm", "which tab", "find the terminal where…", "jump to the Kron session" → `findterm <word…>` (TUI by default; `-l` plain list; `word 2` = match #2). Searches Terminal.app AND iTerm2 (split panes too) plus Claude transcripts, jumps, blinks ONCE dim red. Gotchas: Claude TUIs leave scrollback nearly empty (search the JSONL); iTerm2 needs `contents of session` + `ps -t tty`; a hang where even `ps` hangs is a Mac stall, not findterm (`findterm -l` tells you); Terminal.app + `COLORTERM=truecolor` = garbled TUIs. Page: [`wiki/concepts/findterm-terminal-tab-search.md`](wiki/concepts/findterm-terminal-tab-search.md).

**roulette — random terminal tab to the front (added 2026-12-14):** When the user says "roulette", "pick a random session", "which tab should I read", "too many Claude sessions" → `roulette` (any Terminal/iTerm2 tab or pane; `--agents` = AI CLIs only; `-l` list; `--reset`). Shuffle bag: every tab once per round. Reuses findterm's jump + soft blink. Page: [`wiki/concepts/roulette-random-terminal-tab.md`](wiki/concepts/roulette-random-terminal-tab.md).

**background — tint a terminal tab's background (added 2026-12-21):** When the user says "background pink", "tint this tab", "colour-code my terminals", "reset tab colour" → `background <colour|reset> [title]` (`!background pink` inside `agy`, `/background pink` in Claude). Works in Terminal.app and iTerm2 via ancestor-TTY walk; `reset` re-attaches the master `settings set` so `Clear Dark` translucency is preserved. Page: [`wiki/concepts/terminal-tab-background.md`](wiki/concepts/terminal-tab-background.md).

**session-checkpoint — save & restore live AI CLI sessions across reboots/stalls (added 2026-12-22):** When the user says "checkpoint", "sessions store", "save sessions", "restore sessions", or `/restore` → run [`bin/session-checkpoint`](bin/session-checkpoint) (`save` · `list` · `restore --dry-run` · `restore` · `stalled`). Supports Claude Code, Antigravity (`agy`), Codex, Gemini, Copilot, aider, opencode, and cursor-agent across Terminal.app and iTerm2, preserving `cwd`, conversation/session ID, window `bounds`, `profile`, colors, and `title`.

**Find My — locate a device from the terminal (added 2026-12-09):** When the user says "find my phone", "locate my iPhone", "findme"/"findmy"/"findwife"/"find<name>", "play sound on X", "where's my wife's phone" → `find<key>` (symlinks to [`bin/find-device`](bin/find-device)) or `bin/find-my ping <key|name> [--dry-run]`. Names are PRIVATE in `~/.config/findmy/devices` (key=Find My name); an unknown key prompts from Find My's own list. Driven by direct `AXUIElement` (System Events crashed Find My). Never press by `FMPlatterButton` id — Erase/Remove share it; always verify the panel title. Page: [`wiki/concepts/find-my-play-sound.md`](wiki/concepts/find-my-play-sound.md).

**Finder Settings via `defaults` (added 2026-06-11):** Every checkbox in **Finder ▸ Settings** is a preference key — no UI scripting. When the user says "Finder settings", "show all extensions", "search the current folder", "keep folders on top", "search this Mac", "warn before emptying bin", or names any Advanced/General-pane toggle → use [`bin/finder-settings`](bin/finder-settings) / `/finder-settings` (show · set <name> on|off · search current|thismac|previous · apply). Key map + the `SCev`/`SCcf`/`SCsp` search-scope values are in [`wiki/concepts/finder-settings.md`](wiki/concepts/finder-settings.md). The tool relaunches Finder after any write. **Sidebar pane is NOT a `defaults` job** (`sfl2` store) — see [`wiki/concepts/finder-sidebar-locked.md`](wiki/concepts/finder-sidebar-locked.md).

**Mail flag → routing pipeline (added 2026-05-26):** Fourth instance of the trigger→worker chassis (Finder tag, Voice Memo `#process`, Stickies, now Mail flag). When the user says "mail flag", "flag color", "purple is Free Energy", "tag email to X", "auto-route email", "AppleToolbox mail row" → see [`wiki/concepts/mail-flag-pipeline.md`](wiki/concepts/mail-flag-pipeline.md). Edit `bin/mail-flag-config.json` to add/edit a contract; no rebuild needed. **Critical: Mail Rules cannot trigger on user-flagging (Apple limitation — rule conditions only see incoming-mail attrs), so the polling watcher in AppleToolbox (`MailFlagWatcherRunner`, 30s tick) is the primary path for manual flagging. Manual flag → automation fires within ≤30s. Mail Rules remain useful for "incoming pattern → auto-flag + dispatch" combos.**

**Mac → iPhone push triad (added 2026-05-26):** Three Apple-native, no-UI-hijack CLIs for getting things from terminal to phone. When the user says "send myself", "iMessage me", "imessageme", "push to my phone", "notify iPhone", "send file to phone" → pick by need:

| Need | Tool | Channel |
|---|---|---|
| Text to self (or anyone) | `imessage "text"` | iMessage text bubble — pure AppleScript verb, no UI hijack |
| File to self (screenshot, PDF, .shortcut) | `icloud-drop file --imessage` | iCloud Drive + iMessage URL bubble |
| Background-worker banner | `notify-iphone --title X --body Y` | iMessage-to-self (wraps `imessage` — banner is the iMessage itself, no Shortcut/Automation needed) |

Source: `bin/imessage`, `bin/icloud-drop`, `bin/notify-iphone`. Wiki: [`wiki/concepts/imessage-from-terminal.md`](wiki/concepts/imessage-from-terminal.md), [`wiki/concepts/iphone-notify-pipeline.md`](wiki/concepts/iphone-notify-pipeline.md). **Hard rule:** `bin/imessage` does NOT accept files — System Events keystrokes would hijack Esa's keyboard. Use `icloud-drop --imessage` for any file delivery. See project memory `feedback_never_ui_hijack_active_session.md`.

**iOS Simulator Runtime & Cache Purging (added 2026-11-08):** When multi-gigabyte DMGs in `/System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime/` or dyld caches in `/Library/Developer/CoreSimulator/Caches/dyld/` consume disk space → use [`bin/sim-purge`](bin/sim-purge) / `/sim-purge` (list · dry-run [id|all] · delete <id|all> · prune · cache-remove). **Hard rule:** Never `rm` mounted cryptex DMGs directly; always let `xcrun simctl runtime delete` safely unmount and unregister them. Full runbook + architecture: [`wiki/concepts/simulator-runtime-purging.md`](wiki/concepts/simulator-runtime-purging.md).

**Xcode: writing native Apple code (added 2026-12-28):** ANY request to write, review, test or profile Swift / SwiftUI / App Intents / Siri / FoundationModels code, or to build a native app → read [`xcode/SKILL.md`](xcode/SKILL.md) first (slash `/xcode`). It routes the task to Apple's own agent skills, the ones Apple ships inside Xcode 27, kept in `xcode/apple-skills/` (gitignored). Get or refresh them with [`bin/xcode-skills`](bin/xcode-skills) (`status` · `export` on a Mac with Xcode 27 · `fetch` elsewhere · `list` · `verify` · `doctor`). **Read the Apple skill before writing the Swift**, and check `xcodebuild -version`: the skills describe the Xcode 27 SDKs. `xcrun mcpbridge` (Xcode's live tools) does not start on macOS 15 with Xcode 26.3; `doctor` says so. Page: [`wiki/concepts/xcode-agent-skills.md`](wiki/concepts/xcode-agent-skills.md).

**Metal Toolchain purging (added 2026-12-22):** When the user says "metal toolchain", `com_apple_MobileAsset_MetalToolchain`, or Xcode leftovers eat disk → [`bin/metal-purge`](bin/metal-purge) / `/metal-purge` (list · dry-run · delete <build|all>). Never `rm`. Plain `-deleteComponent` misses old builds; `-buildVersion` reaches them. Page: [`wiki/concepts/metal-toolchain-purging.md`](wiki/concepts/metal-toolchain-purging.md); teaching version: [`wiki/lessons/reclaim-space-from-metal-toolchains.md`](wiki/lessons/reclaim-space-from-metal-toolchains.md).

**Free space vanishing that `du` can't explain (added 2026-12-27):** check Spotlight's hidden index FIRST: `sudo du -sh /System/Volumes/Data/.Spotlight-V100`. A broken one filled the disk to 0 and crash-looped the Mac. Also: with indexing off, `mdfind` silently returns nothing. Page: [`wiki/concepts/spotlight-index-runaway.md`](wiki/concepts/spotlight-index-runaway.md).

**iPhone full, or "Music" is huge with no songs on it (added 2027-01-01):** When the user says "album covers", "iPhone storage full", "Music takes 15 GB but I have no music", "clear the Apple Music artwork" → it is usually cover pictures, not songs. Settings ▸ Apps ▸ Music ▸ Sync Library **off** (not enough by itself), then [`bin/iphone-covers`](bin/iphone-covers) / `/iphone-covers` (read-only count · `delete` dry run · `delete --yes` · `--wait` for the cable). Don't back the covers up. **Measure the phone over the cable before advising; the iPhone Storage labels mislead.** Page: [`wiki/concepts/iphone-music-album-covers.md`](wiki/concepts/iphone-music-album-covers.md). Card: [`features/iphone-covers.feature`](features/iphone-covers.feature).

**Empty canvas, one window at a time (added 2027-01-01):** "empty canvas", "too many windows", "one window at a time", "spotlight for windows", "which window or Safari tab has X" → [`bin/canvas`](bin/canvas) / `/canvas` (`find <words>` · `open`). While Canvas.app runs, only the window Esa is in is visible and it follows along; nothing is closed or moved. Never make Esa run a terminal command for this, and never test with a window that takes the keyboard. Page: [`wiki/concepts/canvas.md`](wiki/concepts/canvas.md).

**Sublime Text heavy, or "what files did I have open?" (added 2027-01-01):** "Sublime opens hundreds of files", "my open tabs", "newest files", "shelf" → [`bin/shelf`](bin/shelf) / `/shelf` (browse · `-l` · `open` · `done` · `unsaved` · `trim`). The cost is Sublime's **windows**, not its files. Never edit its session while it runs, and never drop a buffer that has `contents`: that is unsaved text. Page: [`wiki/concepts/sublime-shelf.md`](wiki/concepts/sublime-shelf.md).

**Disk filling up (added 2026-12-22):** "what is eating my drive", "disk full" → `disk-valve why` (sizes + what grew), `disk-valve` (free space history). New `convey-packs` people keep their clips on the Mini (`.stignore`, last rule). Card: [`features/disk-valve.feature`](features/disk-valve.feature). **Offloading to the Mini, in this order:** (1) compare every file's size with the Mini's real disk, not just Syncthing's index; (2) in a two-way synced folder, add the `.stignore` rule and confirm Syncthing shows the files as ignored, because deleting first deletes them on the Mini too; (3) delete here; (4) count on the Mini again. A file outside a synced folder: `scp`, compare SHA-256, then delete. `.stversions` can hold the only copy, so check before clearing it. Workspace timelapses live on the Mini in `/Volumes/CLOUDCITY4TB/webcam/timelapses/`.

## Repo layout

**Messages statistics:** For "how many iMessages per person/contact", run
`python3 bin/messages-counts`. It reads local Messages and Contacts metadata through
read-only SQLite, reports sent/received totals and separates groups and reactions.
Private reports: `exported/imessage-counts/` (gitignored). See
[`wiki/concepts/messages-automation.md`](wiki/concepts/messages-automation.md).

`/Users/esaruoho/work/apple/`:

- `bin/` — CLI tools and helpers (list: `bin/INDEX.md`); slashes in `commands/`
- `commands/` — zero-roundtrip slash command pointers (install via `commands/install.sh`)
- `scripts/` — launcher + workflow AppleScripts (workflows: `scripts/workflows/INDEX.md`)
- `dictionaries/` — scripting-dictionary probe files (list: `dictionaries/INDEX.md`)
- `topbar/`, `homepod/`, `github-watcher/` — entity sub-packages
- `painpoints/`, `patents/` — Apple UX evaluations + automation patents
- `sources/sal/`, `analysis/sal/` — Sal Soghoian primary-source archive + working docs
- `wiki/` — knowledge layer:
  - **`wiki/INDEX.md`** — auto-generated catalog of every page with one-line description. **Read this first for any topical question.** Regenerate with `/wiki-index` or `python3 bin/wiki-index.py`.
  - `wiki/log.md` — append-only chronological record (ingests, lint passes, migrations).
  - `wiki/README.md` — schema and conventions.

## Wiki schema

| Subdir | Purpose |
|---|---|
| `wiki/entities/` | one page per *thing* — person, app, device, package |
| `wiki/concepts/` | one page per *how X works* — atlas, principle, pattern |
| `wiki/lessons/` | didactic / narrative / runbook |
| `wiki/operations/` | active project state — current work, status, plans |
| `wiki/compiled/` | auto-generated, do not hand-edit |

Each page: one H1, optional `description:` frontmatter, ≤250 lines, cross-link to related pages. After adding or editing, run `/wiki-index` then `/wiki-lint` to refresh the index and catch orphans / oversized pages / broken refs.

When you learn something new and durable, write it to the right subdir, then `/wiki-index`. The catalog is the source of truth for the LLM — keep it fresh.

**Auto-regen on commit (reconnected 2026-12-23):** every `git commit` rebuilds `wiki/INDEX.md`, `bin/INDEX.md`, `scripts/workflows/INDEX.md`, `dictionaries/INDEX.md` and `wiki/compiled/EXPORTERS.md`, and stops if `bin/secret-scan` finds a key, token or card number (this repo is public). It runs from `.githooks/pre-commit.local`, because `git config core.hooksPath` is `.githooks`. **`hooks/pre-commit` is NOT run**, so add new steps to `.githooks/pre-commit.local`. After a fresh clone: `git config core.hooksPath .githooks`. `features/INDEX.md` and the atlas still need their own commands.


## Rule: LaTeX is formatted exactly like Markdown, on EVERY surface that shows model text

A model reply never reaches a human with raw `\frac`, `\( … \)`, `\[ … \]`, `$$ … $$` or math `$x^2$` in it, just as it never shows raw `**bold**`. This applies everywhere a reply is shown or delivered: Apple Notes `#tag` replies, `fm-*` / `fm-chat` / PCC / MLX terminal output, spoken text (`say`), Discord/iMessage, email, convey chat (TUI + web), and any new tool. **Wire it in the same motion as the surface, never as a later fix.**

One converter per runtime. Reuse it; don't write another:

| Runtime | Converter | Tests |
|---|---|---|
| Python / shell (Notes, fm-*, PCC, say) | `~/work/apple/bin/latex2unicode` (`convert()`, or pipe through it); `fm_render.py` already applies it in `md_to_ansi` / `md_to_plain` / `emit_reply` | `~/work/apple/bin/test-latex2unicode` |
| Email HTML | `~/work/apple/shared/format_email.py` (`LatexHTML`) | — |
| Swift apps | `~/work/apple/shared/MarkdownAttributed.swift` | `test-markdown-attributed.sh` |
| Node (convey chat TUI + web) | `~/work/convey/chat/lib/latex-math.mjs` (served to the browser as `/vendor/latex-math.mjs`) | `cd ~/work/convey/chat && npm test` |

The expected outputs are shared (`CHAT_BOOTSTRAP_claude.md` §5 table):
- **Readability:** `\cos(\phi)` → `cos(φ)`; `S\sin\phi` → `S sin φ`; `V_0` → `V₀`; `\frac{\sqrt2}{2}` → `√2/2`; `\hat H` → `Ĥ`; `\mathbb R` → `ℝ`.
- **Layout:** display math inside a list item stays in the item.
- **Left alone:** currency (`$50 and $100`) and raw TeX inside code blocks stay untouched.
- **Unknown commands:** stay visible (`\foo`), never silently mangled.

When a case is wrong, fix the converter and add the case to its test.
