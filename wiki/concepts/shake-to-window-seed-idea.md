---
description: SEED IDEA (undeveloped) — shake the iPhone at one of the Mac's windows; the webcam sees where, the phone's text/document lands in that window and starts. Feasibility, USB variant, and how Apple itself could ship it.
status: seed
---

# Shake-to-Window (seed idea, not built)

> **Status: 🌱 seed.** Logged 2026-12-16 from a conversation with Esa. Nothing is built yet. The working notes are in `analysis/iphone-shake-to-terminal-feasibility.md`.

## The idea
The iPhone holds some text or a document. You **shake the phone at a window** on the Mac, for example one of 4 terminal windows. The Mac's **webcam sees where the shake is**, the content is sent **into that window**, and the process there starts.

The webcam never reads the phone screen. It only answers *"which window was he shaking it at?"*. The phone sends the content itself.

## Why it is plausible
- A shake is a strong visual signal: about 3–6 Hz of motion in one spot. Frame differencing finds it easily, and picking one of 2×2 zones is coarse enough to be robust.
- **Calibrate instead of calculating:** shake once at each window and store the positions. This also handles the camera's mirrored view.
- **Requiring two things together avoids false triggers:** *new content arrived* + *a rhythmic shake* within a few seconds.

## Content channel options
| Link | Channel | Needs an iOS app? |
|---|---|---|
| BT + Wi-Fi | Universal Clipboard (copy on phone → Mac pasteboard) | No |
| USB only | Personal Hotspot over USB → Shortcut "Run Script over SSH" / HTTP to the Mac | No (carrier must allow Hotspot) |
| USB only | Companion app + usbmuxd socket tunnel | Yes |

Delivery is a session-targeted write (iTerm `write text`, Terminal `do script … in tab`). It **never** uses System Events keystrokes. See [findterm](findterm-terminal-tab-search.md) for mapping windows to sessions.

## The one real unknown
How accurately the webcam picks the zone (lighting, posture, camera/screen alignment). Expected: 4 zones are fine, 6+ get flaky. **First experiment:** a webcam-only spike that prints the quadrant; shake 20× per zone; ≥90% correct → build the rest. Fallback: use the phone gesture as the trigger and the window under the pointer as the target.

## Could Apple ship this? Yes, and better
Apple already has nearly every piece:
- **Content transfer:** Handoff / Universal Clipboard / AirDrop, which already moves "what's on this device" to the nearby one.
- **The gesture vocabulary:** NameDrop ("bring the phones together") and Back Tap show that Apple turns physical gestures into transfers.
- **Direction sensing:** the iPhone's **Ultra Wideband** chip already gives AirDrop/Find My a *direction* ("point at the person"). Macs don't have UWB so far. A Mac with UWB could know where the phone is pointing **without a camera**, and that is the clean version of this idea.
- **Vision + Continuity Camera:** hand/body pose on the Mac today, which is what the webcam version uses.
- **Window server knowledge:** only Apple can map "that spot in physical space" to "that window" with no calibration, because it knows the display geometry and the camera position relative to it.

As Apple would frame it: **"Fling" — point or shake your iPhone at a window and what's on the phone goes there.** It fits with Handoff, Sidecar and Universal Control. It's the kind of feature the role behind this repo (Product Manager of Automation Technologies) would have pushed for.

## Related
- [iPhone USB capture probe](iphone-usb-capture-probe.md) — Continuity Camera is single-client; use the built-in camera, not the phone being shaken.
- [iPhone app launch via devicectl](iphone-app-launch-devicectl.md) — the USB command channel to the phone.
- `TODO.md` companion iOS app item — a shake (accelerometer) timestamp would confirm the gesture from the phone side.
