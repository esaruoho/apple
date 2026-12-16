---
description: SEED (undeveloped) — "Fling": shake/point the iPhone at a Mac window and the phone's text/document lands there. Apple could ship it with UWB + Handoff; our webcam version is feasible today.
status: seed
---

# Shake-to-Window ("Fling") — seed idea

> **Status: 🌱 seed, not built.** Logged 2026-12-16. Part of [Apple Could Do It](README.md). Working notes: `analysis/iphone-shake-to-terminal-feasibility.md`.

**In one line:** shake (or point) your iPhone at one of the Mac's windows, and what's on the phone (text, an article, a document) goes into that window, where the process starts.

## Apple could do it, and better than we can
Apple already has nearly every piece:
- **Content transfer:** Handoff / Universal Clipboard / AirDrop, which already moves "what's on this device" to the nearby one.
- **Gestures as transfers:** NameDrop ("bring the phones together") and Back Tap show that Apple turns physical gestures into actions.
- **Direction without a camera:** the iPhone's **Ultra Wideband** chip already gives AirDrop/Find My a *direction*. Macs don't have UWB so far. A Mac with UWB would know which window the phone points at **with no webcam and no calibration**. That's the clean version.
- **Vision + Continuity Camera:** hand/body pose on the Mac today, which is what our webcam version uses.
- **Window server knowledge:** only Apple knows both the display geometry and where the camera sits relative to it, so only Apple can map "that spot in the air" to "that window" with zero setup.

As Apple would frame it: **"Fling" — point or shake your iPhone at a window and what's on the phone goes there.** It fits next to Handoff, Sidecar and Universal Control.

## How we could do it today (webcam version)
The webcam never reads the phone. It only answers *"which window was the phone shaken at?"*. The phone sends the content.
- A shake is a strong visual signal (about 3–6 Hz of motion in one spot). Frame differencing finds it, and choosing 1 of 4 zones is coarse enough to be robust.
- **Calibrate instead of calculating:** shake once at each window and store the positions. This also handles the camera's mirrored view.
- **Requiring two things together avoids false triggers:** *new content arrived* + *a rhythmic shake* within a few seconds.
- Delivery is a session-targeted write (iTerm `write text`, Terminal `do script … in tab`), **never** System Events keystrokes. Window↔session mapping: [findterm](../concepts/findterm-terminal-tab-search.md).

| Link | Content channel | Needs an iOS app? |
|---|---|---|
| BT + Wi-Fi | Universal Clipboard | No |
| USB only | Personal Hotspot over USB → Shortcut "Run Script over SSH" / HTTP | No (carrier must allow Hotspot) |
| USB only | Companion app + usbmuxd socket tunnel | Yes |

## The one real unknown
How accurately the webcam picks the zone (lighting, posture, camera/screen alignment). Expected: 4 zones fine, 6+ flaky. **First experiment:** a webcam-only spike that prints the quadrant; shake 20× per zone; ≥90% correct → build the rest. Fallback: keep the phone gesture as the trigger and use the window under the pointer as the target.

## Related
- [iPhone USB capture probe](../concepts/iphone-usb-capture-probe.md): Continuity Camera is single-client, so use the built-in camera.
- [iPhone app launch via devicectl](../concepts/iphone-app-launch-devicectl.md): the USB command channel to the phone.
- `TODO.md` companion iOS app item: an accelerometer timestamp would confirm the shake from the phone side.
