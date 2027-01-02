# Wiki Log

Append-only chronological record of wiki ingests, queries, lint passes, and structural changes.

Format: `## [YYYY-MM-DD] <verb> | <summary>` so the log is greppable:

```bash
grep "^## " wiki/log.md | tail -5    # last 5 entries
grep "ingest" wiki/log.md            # all ingests
```

---

## [2026-05-21] migrate | wiki/ skeleton created — 20 root .md files moved into entities/concepts/lessons/compiled

Initial three-layer split per Karpathy LLM Wiki post. Raw sources stay in `sources/` / `dictionaries/` / `patents/` / `whiteboards/`; executing layers stay in `bin/` / `commands/` / `scripts/`; the new `wiki/` is the LLM-owned knowledge layer. 50 cross-ref rewrites in skill.md / README.md / CLAUDE.md. Generators (`bin/workflow-gen.py`, `bin/gen-skill-indexes.py`) updated to write into `wiki/compiled/`.

## [2026-05-21] ingest | 14 standalone memory files promoted from memory/ into wiki/

`app_plist_probe`, `clipboard_rich_text_recipe`, `mail_smartbox_writes_dead`, `quicktime_pro_scriptability_cliff`, `safari_export_schema_gotchas`, `sal_cross_decade_lineages`, `steve-jobs-rbi`, `tier_5_backdoor_pattern`, `vocal_shortcuts_trigger_position`, `voice_memos_tsrp_atom` → `wiki/concepts/`. `hey_sal_v0_seven_layers`, `sal_session_717_replication_state`, `wwdc_archive_complete` → `wiki/operations/`. `whiteboard_knob` → `wiki/entities/`. One session-recap deleted. MEMORY.md trimmed 301 → 96 lines.

## [2026-05-21] migrate | skill.md tome → index (1,265 → 130 lines)

38 H2 sections extracted to wiki/ pages. New skill.md keeps frontmatter + User Context + conditional Boot Protocol + wiki index. Boot now skips `sal-archive-status.py` unless the message mentions Sal / WWSD / archive / transcript / dashboard / status.

## [2026-05-21] lint | dedup pass — 12 pages had "## From skill.md" appendices, all merged

App-probe, pattern-reusability, thought-multiplier, loupedeck-window-management, whiteboard-knob, sal-like, mail-smart-mailboxes-dead, vocal-shortcuts-trigger, github-watcher rewritten to single coherent pages. Sal-soghoian, automation-tiers, spotlight-automation: appendix stripped (existing top covered everything in deeper detail). One unique nugget saved: principles #28-30 (WWDC 2016 Session 717 Tier 2) inserted into sal-soghoian.md as new Tier 2 section.

## [2026-05-21] build | wiki-index + wiki-lint pipeline + INDEX.md + log.md

`bin/wiki-index.py` auto-generates `wiki/INDEX.md` from filesystem walk + frontmatter/H1/first-paragraph. `bin/wiki-lint.py` checks orphans, oversized pages (>250 lines), broken cross-refs, `## From skill.md` regressions, missing H1, stale memory-type frontmatter. Slash wrappers: `/wiki-index` and `/wiki-lint`. skill.md shrunk further by replacing inline index with pointer to `wiki/INDEX.md`.

## [2026-05-22] build | ASObjC promoted to Tier 1.5 — default tool order changed

After Sal's 2026-05-22 reply to Esa pointing at AppleScriptObjective-C for file management + tags, the skill discovered a missing tier. ASObjC has shipped since macOS 10.6 (2009) but had zero wiki coverage. Promoted to Tier 1.5 in the automation atlas (between AppleScript and App Intents) and made the **default** in the language-order hierarchy. New artifacts:

- `wiki/concepts/asobjc.md` (concept page, postmortem, migration recipes, pre-flight rules)
- `bin/asobjc-tag-demo.applescript` (minimum-viable read pilot)
- `bin/tag-asobjc.applescript` (A/B reimplementation of `bin/tag` core I/O — names-only)
- `bin/tag-asobjc-full.applescript` (color-preserving pilot using NSPropertyListSerialization + xattr round-trip)
- `bin/cocoa-class-probe` (SDK-header + ObjC-runtime probe — PUBLIC / RUNTIME-ONLY / ABSENT; required before any Cocoa class name appears in a proposal)

Tool-order patches applied to `skill.md`, `wiki/concepts/wwsd-decision-tree.md`, `wiki/concepts/apple-native-only.md`. Comparison matrix in WWSD now has an explicit AppleScript+ASObjC row. Memory rules: `feedback_check_both_taxonomy_axes` (root-cause of missing tier) + `feedback_probe_before_naming_cocoa_classes` (no more hallucinated class names).

Two findings worth carrying forward: (1) `NSURLTagNamesKey` is names-only — color preservation requires the NSPropertyListSerialization + xattr round-trip recipe; (2) `NSSavedSearch` is ABSENT in public headers — the `.savedSearch` plist IS the API, so `bin/smart` and `bin/show` stay in Python (`plistlib`).

## [2026-05-22] migration | "Delete Immediately" Quick Action → ASObjC NSFileManager

First production-shipped ASObjC migration. `bin/build-delete-now-shortcut.py` rebuilt with the embedded AppleScript body using `NSFileManager removeItemAtURL:error:` instead of `do shell script "/bin/rm -rf"`. Per-item typed `NSError` summary dialog on failure. Smoke-tested on shell-hostile filenames: normal, spaces, `Ünicode-böld‐文件.txt`, directories, and a missing path — all handled correctly without shell quoting. Shortcut regenerated and signed.

New AppleScript idiom logged in `wiki/concepts/asobjc.md`: don't destructure dual-returns with `set {a, b} to ...` (ambiguous type inference yields cryptic compile errors); use `set r to (...)` then `item 1 of r` / `item 2 of r` instead.

## [2026-06-01] build | Fleet × Panel — the inter-computer script runner + eppc transport

Unified Fleet (device roster) and Apple Panel (action registry) into one runner: pick a machine, see its capabilities, run a script there, get the result back. `bin/apple-panel` gained `--actions-json` + `--run <id>` (one curated executor); `bin/machine-card` publishes `panel_actions[]` (computed LIVE, not cached — caching it for 6h is what briefly emptied the Mini's card). `fleet/Fleet.swift` renders a RUN face per card + dispatches: localhost via `apple-panel --run`, peer via `bin/panel-worker` over the Syncthing `panel-inbox`/`panel-results` (5th trigger→worker chassis instance; curated id is the allowlist, no network exec). Mini's panel-worker wired into Cloudcity-Boot pane-8 wrapper. `bin/syncthing-nudge` (POST /rest/db/scan) cut remote-run latency from ~38–76s to ~6s. Native `panel-app/ApplePanel.app` (WKWebView) wraps the panel as a real Mac app (fixed a stdout-block-buffering hang via `python3 -u`). Third transport added: **eppc / Remote Application Scripting** — `bin/eppc-probe` drives a peer's REAL apps (Finder/etc.) synchronously, ~4s; APPS·eppc face on peer cards. eppc auth is per-connection (keychain doesn't reliably cache it on Sequoia→Tahoe — settled, see `wiki/concepts/apple-events-and-remote.md`); `bin/eppc-auth` + the one-connection "snapshot" probe mitigate. Docs: `wiki/concepts/fleet-panel-unification.md`, `apple-events-and-remote.md`, `lessons/apple-events-deep-dive.md`. Also shipped `bin/disk-overview` (`/disk-overview`) — Disk-Utility-style volume snapshot.

## [2026-06-01] build | Apple Silicon on-device ML as an automation surface

Probed + mapped the stack (Vision, NaturalLanguage, Speech, SoundAnalysis, Core ML, Create ML, and macOS-26 FoundationModels) in `wiki/concepts/apple-silicon-ml.md`. Shipped Apple-native tools: `bin/vision-ocr` (Vision OCR, ~2s/page; great on single-column, interleaves columns + garbles math on multi-column academic scans, so it's opt-in not the archive default); `bin/fm` (FoundationModels on-device LLM — proven on the Mini, `--check`→available, ~2s replies); `bin/speech-transcribe` (Speech STT — run-loop gotcha: SFSpeechRecognizer callbacks come on the main run loop, spin RunLoop.main, don't block on a semaphore); `bin/transcribe-bench` (Apple Speech vs Whisper). Honest benchmark: Whisper more accurate (punctuation/casing), Apple Speech ~5× faster.

## [2026-06-01] incident | "Mini bridge dead" is usually LAPTOP disk — bridge-doctor

The recurring "OMG the Mini is dead" was a misdiagnosis: stale heartbeats / file-bridge timeouts were caused by THIS laptop hitting Syncthing's `minDiskFree` guard (1% of 1.8TB ≈ 18GB) — below it, Syncthing silently won't write incoming files (47 "insufficient space" errors), so the Mini's heartbeats/outbox never land. The Mini was healthy throughout. Freeing ~30GB of caches (Whisper models, huggingface, Homebrew) cleared it and the bridge round-trip recovered instantly. Shipped `bin/bridge-doctor` (`/bridge-doctor`) — checks laptop disk vs the guard FIRST, then folder errors + heartbeats, plain verdict. Memory rule `feedback_bridge_dead_is_laptop_disk`. Diagnosis order: disk first, SSH second, panic never.

## [2026-06-01] fix | Blank _ocr.pdf — pdf-lib copyPages corrupts CCITTFax; rebuilt 7, fixed upstream

PDFWorkshop produced 7 blank/corrupt `_ocr.pdf` (of 371). Root cause (read from batch-ocr.mjs): `buildOcrPdf` used pdf-lib `copyPages`, which corrupts CCITTFax-G4 image streams on fax-scanned books — CoreGraphics AND MuPDF both fail to decode. The `.txt` text was always intact. Built `bin/ocr-pdf-rebuild` (clean scan + `.txt` → searchable PDF via PyMuPDF: preserves images, adds invisible text layer). Located all 7 originals in `merlib-dump/sources` + the Mini's uploads; rebuilt all 7 into proper searchable PDFs placed next to their sources as `_ocr.pdf`. Fixed the root cause upstream: PDFWorkshop `buildOcrPdf` now uses PyMuPDF (`build_ocr_pdf.py`), node-checked + live-tested, committed `1589f05`. Ledger: `wiki/operations/blank-ocr-pdfs.md` (RESOLVED).

## [2026-10-10] ingest | Finder Favorites read-only archive decoding

Added `concepts/finder-sidebar-reading.md`: Foundation/ASObjC recipe verified against 35 saved Favorites on Sequoia 15.6.1, all bookmarks resolved without stale flags. Distinguished reading from the existing editing warning and corrected the Apple skill routing text. Public documentation omits personal Favorites URLs.

## [2026-10-10] diagnose | Selected scan needs automatic Cloudcity OCR

Added `concepts/pdf-analysis-ocr-fallback.md`: traced ScaffFinder’s empty extraction to a six-page image PDF, added an automatic Syncthing handoff, found repeated GLM output, and verified a bounded Cloudcity-native Vision fallback returning 25,999 characters without modifying the original. Implementation and report-card/session live in the FinderSearch workspace.

- 2026-10-11: Verified original Milewski PDF → cloudcity-llm attachment receipt (matching SHA256) → remote Vision extraction → gemini-3.1-flash-lite → actual Gmail reply. Found and tested explicit HTTP 413 attachment-free reply fallback. Proof: `analysis/proofs/milewski-email-proof.md`. Repair pushed; live worker deployment remains blocked by preserved Mini working-tree changes.

- 2026-10-11: Corrected the Milewski email proof after Esa identified missing voices. Recovery had bypassed viewpoint/material mode. Added a shared document editor contract for inbound, compose and recovery; verified fourteen sections in the actual corrected sent email and matching Gmail receipt. See `analysis/proofs/milewski-corrected-analysis.md`.

## [2026-11-08] build | Simulator runtime & cache purging — xcrun simctl + bin/sim-purge

Documented the safe, canonical Apple tooling for discovering, dry-running, unmounting, and purging multi-gigabyte iOS Simulator runtime cryptex disk images (DMGs) and companion host dyld shared caches. Solved the 11.6 GB space reclamation issue where raw `rm` fails due to active kernel mounts on `/Library/Developer/CoreSimulator/Volumes/<Build>`, `_nsurlsessiond` / root ownership, and `simdiskimaged` tracking.

- Added `wiki/concepts/simulator-runtime-purging.md` (architecture, 3-step purge runbook, manual cache maintenance).
- Added `bin/sim-purge` CLI wrapper (list, dry-run, delete, prune, cache-remove) + `/sim-purge` slash pointer (`commands/sim-purge.md`).
- Added routing note to `skill.md`. Cleaned 11.6 GB on live host (iOS 26.3 runtime 23D8133 + dyld cache + 11 unavailable device stubs).


## 2026-12-16 — seed idea: Shake-to-Window
Logged undeveloped idea `apple-could-do-it/shake-to-window.md` (hub: `apple-could-do-it/README.md`) (webcam sees where the iPhone is shaken → content lands in that window). Working notes: `analysis/iphone-shake-to-terminal-feasibility.md`.

## 2026-12-24 — Convert to 320k MP3 Quick Action
Added `wiki/concepts/convert-to-mp3-quick-action.md`: why the Quick Action failed on FLAC, how it works now through `bin/mp3`, and how to build and test one.

## [2026-12-27] diagnose | Spotlight index runaway filled the disk
Added `concepts/spotlight-index-runaway.md`: a broken Spotlight index took the laptop to 0 GB free and into a crash loop on 2026-12-26; turning indexing off freed about 300 GB. Covers symptoms, checks, how to stop it and how to turn it back on safely. Routed from `skill.md` and `spotlight-automation.md`.

## [2027-01-01] diagnose | The iPhone's hoard of album covers
Added `concepts/iphone-music-album-covers.md` and `bin/iphone-covers`: "Music" used 15 GB on a phone with about 10 MB of songs. It was 57,904 cover files, a third of them already unused. Deleting them over the cable freed 14.6 GB. Routed from `skill.md`.

## [2027-01-01] diagnose | Sublime Text reopened 302 windows at every launch
Added `concepts/sublime-shelf.md`, `bin/shelf` and `sublime/shelf_plugin.py`: files now open as tabs in one window, and every file that was open is on a newest-first list. Routed from `skill.md` and `windowserver-watchdog-logout.md`.

## [2027-01-01] build | Canvas: an empty screen, one window at a time
Added `concepts/canvas.md`, `canvas/Canvas.app` and `bin/canvas`: one search over terminals, Claude sessions, Safari tabs and window titles, and only the chosen window is shown. Routed from `skill.md`.

## [2027-01-02] build | reminders-editor: create and complete reminders
Added `entities/reminders-editor.md`: creating in a named list, completing, how it was tested, and the EventKit timezone trap. Same program as `reminders-exporter`.
