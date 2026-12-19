# Why the iPhone-screen scan was junk (2026-12-19)

Scan: `~/Documents/BookScan/book-2026-12-19-165212/` (25 pages, *Out of the Shadows*, J. V. Moloney 2005).

## What the page images contain (pages 4 and 10 inspected)
- The Camera app's **grid lines** across the text.
- Yellow **Live Text / focus brackets**.
- The **0.5 / 1× / 2 / 5 zoom buttons** and the edge of the shutter. My fixed crop missed them because the
  phone-screen frames don't arrive in the orientation I assumed.
- A **finger** in the frame, and a skewed page.
- **Low resolution: about 800–1000 px wide.** That is a copy of the phone's *display*, not the camera sensor.

## Root cause
Recording the phone's screen makes the **viewfinder** the picture. Whatever the Camera app draws ends up
in the scan, and the resolution can never exceed the screen's. No crop fixes the resolution.

## The professional fix: the viewfinder is not the shutter
| Option | Viewfinder | Picture taken from | Quality |
|---|---|---|---|
| A. **Real iPhone photos** (recommended) | iPhone Camera app, seen in GlassMirror | You press the phone's shutter. The Mac pulls the original photo over USB (ImageCaptureCore), then the engine flattens, reads and adds it to the PDF | 12–48 MP, no overlays, the phone's own focus and exposure |
| B. Continuity Camera | GlassMirror's clean preview | Camera stream / AVCapturePhotoOutput stills | about 1920×1440 video or 12 MP stills, no overlays, automatic capture |
| C. Screen (today) | Camera app | Screen recording | junk, as shown above |

Option A keeps what you liked (seeing the Camera app and choosing focus) and gets real photos. Option B keeps
hands-free automatic capture with no overlays.

Either way, turning off Settings ▸ Camera ▸ Grid also helps.
