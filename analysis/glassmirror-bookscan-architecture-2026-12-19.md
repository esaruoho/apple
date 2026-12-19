# GlassMirror × BookScan — the professional way (2026-12-19)

## Recommendation

**Not GlassMirror → Mirror.app, and not copy BookScan into GlassMirror.** Split BookScan into an
*engine* and *front-ends*:

- **`shared/BookScanEngine.swift`** — frames in, pages out. Steady-detection, new-page check,
  page outline (Vision rectangle), perspective flatten, upright, OCR, PDF + TXT writing, undo.
  No window, no globals, no device choice. Callbacks: `onStatus`, `onQuad`, `onPage`.
- **Front-end 1: `bin/bookscan`** (CLI + its own window) — kept, becomes a thin shell over the engine.
- **Front-end 2: GlassMirror** — right-click **Scan Book…**: adds a video-data output to the
  session it already runs, feeds frames to the engine, draws the page outline + page count on the glass.

## Why this shape

1. **The phone can feed only one app at a time.** Today the user has to quit GlassMirror before
   running bookscan. If the viewer and the scanner are the same process, that problem disappears:
   you look at the iPhone Camera app in GlassMirror and the scan runs on the same frames.
2. **One copy of the scan logic** (reuse-before-re-rolling rule). Fixes such as the
   Camera-app-chrome crop land once and both front-ends get them.
3. **Mirror.app is a different product**: glass over the *screen behind it* + the talk-show stage
   (873 lines, ScreenCaptureKit, Live Text, host video). Merging a camera scanner into it mixes two
   jobs and two permission sets. GlassMirror stays "a mirror, nothing else" until you right-click Scan.
4. **The engine is testable headlessly**: feed it saved PNG frames, assert pages/PDF out, and gate
   `build.sh` on it (test-renderers-headlessly rule).

## How close we are

| Piece | State |
|---|---|
| Scan logic (steady, new page, flatten, OCR, PDF) | exists in `bookscan/BookScan.swift`, written in script style with globals |
| iPhone-screen source | done: `bookscan --screen` + GlassMirror both reach it |
| Viewer with rotate / flip / fit | done in GlassMirror |
| Engine extracted as a class | **to do**: the main job |
| GlassMirror "Scan Book…" mode + overlay | to do: small once the engine exists |
| Crop the Camera app's buttons (by fixed position) | to do, after the first real scan shows whether it's needed |
| Headless engine test | to do |

## Order of work

1. Do one real `bookscan --screen` run with a book, to get baseline quality.
2. Extract `BookScanEngine` and move the bookscan CLI onto it with identical behaviour
   (re-run the same book and compare).
3. Add Scan Book… to GlassMirror on the same engine.
4. Add the chrome crop and the headless test, and update both report cards.
