# BookScan + GlassMirror — status (2026-12-19)

## Where it stands
- **Shared engine:** `shared/BookScanEngine.swift` (commit 76fdd9db). Both front-ends use it. Headless test `bookscan/tests/run.sh`: ALL PASS.
- **bookscan CLI** (`bin/bookscan`): Continuity Camera mode (preview window, motion-based "still", one shot per page, log) plus `--screen` mode (f9f5a744).
- **GlassMirror Scan Book** (751503de, 3d07d4a2): the iPhone Camera app (seen through GlassMirror) is the viewfinder, and you press the phone's own shutter. `iphone-import --watch` pulls the original photo over USB and the engine flattens it, runs OCR and appends it to the PDF. The scan starts by itself when the iPhone screen is showing.

## Evidence
- `book-2026-12-19-165212` (screen mode): 25 pages, 4 near-duplicates. Images are junk: Camera-app grid, buttons, ~1000 px (see `analysis/bookscan-screen-capture-junk-2026-12-19.md`). Superseded.
- `book-2026-12-19-170021` (real-photo mode): 1 page, **2989×4492** (13 MP). This is the first real-photo page, so only one data point so far.

## Next
1. Do a 10–20 page run in GlassMirror Scan Book. Check that every shutter press arrives once and in order, and that OCR is good.
2. Turn off Settings ▸ Camera ▸ Grid (cosmetic, since real photos don't include it).
3. Decide whether automatic Continuity mode (`bookscan`) is still wanted, now that the shutter-press mode works.
