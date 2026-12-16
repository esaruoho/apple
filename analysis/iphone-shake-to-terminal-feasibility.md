# iPhone "fling text at a terminal window" — feasibility (2026-12-16)

**Question:** Text on the iPhone. Bluetooth + Wi-Fi on, on both devices. Shake the phone at part of the Mac screen while the webcam watches. The text lands in that terminal window and the process starts.

**Verdict:** Feasible. The idea splits into three jobs, and each needs a different channel. The webcam can't do all three.

## 1. Trigger — the "shake"
- iOS has no Shortcuts trigger for shaking the phone. **Back Tap** (Settings ▸ Accessibility ▸ Touch ▸ Back Tap, double or triple tap) is the nearest built-in gesture, and it can run a Shortcut. No app is needed.
- A real shake (accelerometer) needs a small companion iOS app. That's the same app already on the TODO for front camera and screen capture, so the two could be built together.

## 2. Payload — the text
Don't make the webcam read the phone screen. Glare, angle and small fonts make OCR unreliable. Send the bytes instead:
- **Universal Clipboard** (Handoff over BT+Wi-Fi): copy on the phone and it's on the Mac pasteboard about a second later. A Mac watcher polls `NSPasteboard.changeCount`. This needs no build.
- Or the Shortcut's **"Run Script over SSH"** action, or a file in iCloud Drive or Syncthing. These are more explicit and carry metadata.
- For a document, the share sheet → Shortcut → same channel.

## 3. Target — "that segment of the screen"
This is the only part where the webcam helps, and only roughly:
- Vision (`VNDetectHumanHandPoseRequest` plus phone detection) can tell left, centre or right, or which monitor. It can't pick one exact window out of many. The camera faces you, not the screen, so the direction of the gesture is mirrored and has to be inferred.
- Reliable alternatives:
  - the window under the mouse pointer;
  - the frontmost terminal;
  - a spoken or typed key word in the payload (`@kron`), resolved with `findterm`;
  - roulette-style "last focused".
- A hybrid works well: the webcam picks the screen region, and the most recently active terminal in that region wins.

## 4. Delivery + start the process
- Never use System Events keystrokes. They would type into whatever window is in front (see the "never UI-hijack" rule).
- iTerm2: `tell session id X to write text "…"` writes to that one session. Terminal.app: `do script "…" in tab`. `findterm` already maps windows to tabs, ttys and sessions.
- For a Claude session, a queue file or `claude -p` gives a cleaner start than injecting text.

## Build order (cheapest first)
1. Back Tap → Shortcut "send selected/clipboard text" → SSH/Syncthing drop → `bin/fling-recv` → iTerm `write text` into the frontmost terminal. **No webcam yet. About one evening of work.**
2. Add a webcam region picker (Vision hand position → screen third → that region's terminal).
3. Build the companion app for a true shake gesture, sharing the build with the front-camera/ReplayKit item.

## Reuse
`findterm` (window↔session mapping), `iphonemirror` / Continuity notes (camera single-client caveat: Continuity Camera on the iPhone and webcam use don't conflict, but the phone can't be the camera *and* the sender's screen mirror), `bin/vision-ocr` only as a fallback for paper documents held up to the webcam.

## Revision — the webcam's job is to see WHERE the shake happens (Esa's clarification)

The webcam never reads the phone. It works out **which of N windows** (say 4 quadrants) the phone is being shaken at. The phone only sends the text.

**Feasible, and simpler than section 3 suggested:** a shake is a very clear signal on camera. Hand-held shaking runs at roughly 3–6 Hz and stays in one spot. Frame differencing (or Vision optical flow) gives a "motion energy" blob. Its centre picks the quadrant. A 2×2 grid is coarse enough to be robust.

- **Geometry:** the camera sits above the screen and faces you, so the phone appears **mirrored** left↔right. Don't calculate it. **Calibrate:** shake once at each of the 4 windows and store the 4 centres. After that, the nearest centre wins. Recalibrate if you move the laptop or your chair.
- **No iOS app needed:** (1) copy the text or document on the iPhone, and Universal Clipboard puts it on the Mac; (2) shake the phone in front of a window; (3) the Mac watcher sees the clipboard change plus a shake in quadrant Q within a few seconds, and sends the payload to the terminal session in Q.
- **Ignoring false triggers:** only act when *a new clipboard* AND *a shake* happen together, and require about 1 s of rhythmic motion (a hand waving while talking won't qualify). Optionally check that the phone is in the hand box (Vision hand pose).
- **Window map:** read the 4 window frames (`CGWindowListCopyWindowInfo` / iTerm bounds) and pick the window whose screen area matches the calibrated quadrant. Delivery: iTerm `write text` to that session. Never simulated keystrokes.
- **Later:** a companion app adds an accelerometer timestamp, and the shake is confirmed when the phone and the webcam agree on the time. That gives near-zero false triggers.

Build: `bin/shakefling` (Swift: AVCapture → motion energy → quadrant; NSPasteboard watcher; session dispatch) plus a `calibrate` subcommand. Camera note: if Continuity Camera is the active webcam, the phone can't also be the one being shaken. Use the built-in FaceTime camera.

## USB-only + "is this a pipedream?" (2026-12-16)

**USB only, no BT/Wi-Fi:** Universal Clipboard dies (Handoff needs BT+Wi-Fi). Payload alternatives over the cable:
- **Personal Hotspot over USB**: the Mac gets a network interface (172.20.10.x). An iPhone Shortcut using "Run Script over SSH" (or an HTTP POST) can reach the Mac over the cable. This needs Hotspot to be allowed on the carrier plan. No app needed.
- **Companion app + usbmuxd tunnel** (iproxy-style socket over the cable): no network at all, the most robust option, but it means building an iOS app.
- `devicectl device copy from` only reads the containers of apps you developed yourself.
The webcam half doesn't care about the link.

**Honest risk read:** the plumbing (payload → right terminal) is proven technology. Nothing new is needed there. The only uncertain part is **how reliably the webcam picks the right quadrant**: lighting, you leaning, and how far the camera view lines up with the screen windows. Expected: 2–4 big zones are fine, 6+ get flaky, so it's not a pipedream at 4. Cheap way to find out: a ~1-hour **spike** that only does webcam → shake → print quadrant. Shake 20× per zone. ≥90% correct → build the rest; <90% → fall back to "window under mouse pointer" as the target and keep the phone gesture as the trigger.
