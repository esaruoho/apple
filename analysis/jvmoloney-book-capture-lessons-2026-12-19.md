# Book capture: lessons from jvmoloney (2026-12-19)

## What failed
- Live auto-capture (BookScan / GlassMirror screen) — screen frames are ~1000 px with Camera UI; junk.
- GlassMirror + USB importer — fragile: phone must be unlocked, one client at a time (GlassMirror's importer fought the manual pull), restarts split books across folders, a family photo got pulled in, burst photos were dropped.
## What worked
- Esa shooting with the iPhone Camera app; full-res originals pulled over USB in one batch; Esa naming pages.

## Recommended
1. ~~Notes ▸ Scan Documents~~ REJECTED by Esa: needs manual corner correction, only ~20–25 pages per scan. Capture = plain Camera app (what worked).
   (old idea: Notes ▸ Scan Documents (or Files ▸ Scan Documents): Apple's own edge detection,
   flattening, multi-page, auto-shutter; one PDF per book; syncs via iCloud. No Mac app, no cable.
2. One Mac command for the rest (to build: `bin/bookshoot <project>`): pick up the scanned PDF (iCloud Notes/Files)
   or pull Camera photos since a time; order pages by the printed page number (Vision reads the number),
   compare against a PAGES.md listing blanks, report gaps; build the PDF; `convey ocr-submit` automatically.
