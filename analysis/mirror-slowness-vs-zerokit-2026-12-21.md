---
title: "Mirror is slow: is ZeroKit (direct-to-Metal UI) the answer?"
date: 2026-12-21
type: assessment
source: https://github.com/OskarGroth/ZeroKit (README read 2026-12-21)
---

# Mirror is slow: is ZeroKit the answer?

## What ZeroKit is
Oskar Groth's showcase: the whole UI rendered straight to Metal inside one NSView/UIView. There is no retained view tree. It runs at 120 Hz, uses 0 Hz at idle, and has lazy NSAccessibility. It is meant to be copied piece by piece ("shadcn/ui for Metal"), not adopted as a framework. Useful parts:
- the CoreText GlyphAtlas plus a Markdown layout engine (100 MB documents);
- the Liquid Glass shader;
- the `--agent-inspect` / MCP inspector, so an agent can verify GPU UI headlessly.

## Where Mirror's time actually goes (read from Mirror.swift, 2026-12-21; not profiled)
1. **Screen capture never sleeps.** ScreenCaptureKit runs at 60 fps with `sampleHandlerQueue: .main`. Every frame lands on the main thread, *even while the glass is frozen*: `show()` drops it after the `frozen` check. Reading and selecting happen while frozen, so the main thread is busy for nothing exactly when you use it.
2. **Live Text OCR runs one region after another** (`for r in regs { await analyzer.analyze … }`) on the main actor whenever you freeze.
3. **A 0.5 s HTTP poll** of bin/host (Python) runs forever. Each reply re-parses JSON on main.
4. **The answer panel is a WKWebView** (separate web process; markdown-it + KaTeX on every render).
5. **Hue costs ~10 s** per selection: one `rg` pass over merlib-dump + convey-packs.

ZeroKit addresses rendering cost (view trees, scrolling, animation). None of 1–5 is a rendering cost. Porting Mirror to Metal would not make any of them faster.

## Recommendation
Fix 1–3 first. They are small changes:
- pause the capture stream while frozen (or capture off-main at a low frame rate);
- run OCR on the regions concurrently, off the main actor;
- poll only while something is pending, or use a long-poll / server-sent events.

Then profile (Instruments: Time Profiler) and see what remains. Take ZeroKit pieces only for a measured rendering problem. The likely candidate is the answer panel: its Markdown/GlyphAtlas could replace the WKWebView. For Hue's 10 s, use a prebuilt index (SQLite FTS5 over the archive) rather than rg each time.
