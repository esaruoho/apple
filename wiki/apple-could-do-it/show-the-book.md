---
description: SEED (undeveloped) — "Show the Book": an iPhone on a stand (USB/Continuity Camera) watches you turn pages; each steady new page is auto-captured, de-skewed, OCR'd and appended to a self-updating searchable PDF on the Mac. No 25-page limit, no Notes, no batch "bake" step.
status: spike
---

# Show the Book — seed idea

> **Status: 🧪 spike.** Logged 2026-12-16; first sketch built same day: `bin/bookscan` (`bookscan/`). Part of [Apple Could Do It](README.md).

**In one line:** put the iPhone on a stand, show it the book one page at a time, and a searchable PDF grows live on the Mac. You never collect 300 photos and then convert them to a PDF.

## Apple could do it, and almost has
- **Notes ▸ Scan Documents** (VisionKit `VNDocumentCameraViewController`) already does the hard part: it finds the page, waits until the camera is steady, shoots, and de-skews. It's capped per scan (≈25 pages) and lives inside a note, so the cap is a product decision, not a technical one.
- **Desk View** (Continuity Camera, macOS 13+) already gives a **top-down view of the desk** from a phone mounted on the Mac. That's half of a book scanner.
- **Live Text / Vision** OCR runs on the Neural Engine on both devices.
- **PDFKit** writes searchable PDFs natively.

As Apple would frame it: **"Book Mode" in Scan Documents / Desk View: unlimited pages, page-turn detection, two-page spread splitting, one searchable PDF in Files/Books.** Everything needed is already in their own frameworks.

## How we could do it today: fully ourselves, no iOS app for v1
Pipeline on the Mac (Swift + Vision + PDFKit, all Apple-native):
1. **Camera:** iPhone on a stand as a **Continuity Camera** (rear camera; wired USB connection supported). Check on this Mac that it's reachable via `AVCapturePhotoOutput` for full-resolution stills (Apple documents high-res photo capture for Continuity Camera, up to ~12 MP). The fallback is 1080p/4K video frames.
2. **Page detector:** `VNDetectDocumentSegmentationRequest` (or rectangles) on the live preview.
3. **Auto-shutter = "steady + new":** the page quad has stayed still for about 0.5 s (hand gone) **and** it differs from the last captured page (`VNGenerateImageFeaturePrintRequest` distance). This prevents double shots and catches each page turn. Optional click sound and screen flash for feedback.
4. **Clean:** `CIPerspectiveCorrection` to flatten the page, split two-page spreads at the gutter, optionally de-curl later.
5. **Live OCR:** `VNRecognizeTextRequest` locally on the Neural Engine (the same light step as `bin/vision-ocr`). This is the light Neural Engine step the rules allow, not ocrmypdf/tesseract.
6. **Self-updating PDF:** append the page plus an invisible text layer with PDFKit and rewrite after each page, so the open PDF is always current and searchable. Also write a `.txt` alongside.
7. **Optional heavy finish:** when the book is done, `convey ocr-submit` it for the full Cloudcity OCR pass and the archive pipeline (manifest, ledger).

Controls: a menu or simple screen showing the page count and the last thumbnail, with **undo last page**, **pause**, **new book**, and a page-number check. Feeding it into the archive (bookloop, deep-read) comes for free once the PDF exists. That's "show the book to the agent".

Throughput estimate: about 3–5 s per page, so a 300-page book takes roughly 20–25 minutes of page turning.

## Variants
| Option | Pro | Con |
|---|---|---|
| Continuity Camera (v1) | No iOS app, Mac does everything | Resolution limited to what Continuity Camera delivers (to verify) |
| Companion iOS app (48 MP + usbmuxd over USB) | Maximum quality, works with no network | Need to build and install an iOS app |
| Desk View feed | Already top-down | Lower resolution, warped ultra-wide |

## The real unknowns
1. **Resolution:** whether Continuity Camera stills are sharp enough for small print. First experiment: capture 10 pages of a dense book, OCR them, check the character error rate.
2. **Book curl near the gutter:** flat sheets are easy, thick books bend. A V-shaped cradle or a glass plate fixes most of it, and de-warping in software is the stretch goal.
3. **Reliable steady+new triggering** with real hands: tune the thresholds over one test chapter.

## Related
- [Shake-to-Window](shake-to-window.md): the sibling idea (the phone as the input to the Mac).
- [iPhone USB capture probe](../concepts/iphone-usb-capture-probe.md): Continuity Camera is single-client and must be made visible to capture apps.
- `bin/vision-ocr`, `bin/ocr-pdf-rebuild`: existing Vision OCR + PDF rebuild pieces to reuse.
