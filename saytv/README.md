# SayTV

Say a word, the Apple TV in the living room draws it. "Circle" → a circle.

Report card: [`../features/saytv.feature`](../features/saytv.feature) · wiki: [`../wiki/entities/saytv.md`](../wiki/entities/saytv.md)

## How it works

A tvOS app cannot use a microphone (the Speech framework is not in the tvOS SDK, and the
Siri Remote's mic is Siri's only). So the Mac listens and the TV draws:

```
you say "circle" → Mac mic → on-device speech (host/host-listen)
                 → bin/saytv → http://<apple-tv>:8765/say?text=circle → SayTV app → ●
```

The TV app announces itself over Bonjour (`_saytv._tcp`), so `saytv` finds it without an address.

## Pair the Apple TV (once, at the TV)

1. Apple TV: **Settings ▸ Remotes and Devices ▸ Remote App and Devices**. Leave that screen open.
2. Mac: **Xcode ▸ Window ▸ Devices and Simulators**. "Living Room AppleTV" appears under Discovered.
   Click **Pair** and type the code the TV shows.
3. `saytv install` — builds, signs and installs the app, then opens it.
4. The first time, the TV asks whether SayTV may use the local network. Choose **Allow**.

## Use

| Command | What it does |
|---|---|
| `saytv on` | open SayTV on the Apple TV (put this on the hardware button) |
| `saytv listen` | Mac microphone on; say "circle", "red star", "clear" |
| `saytv go` | `on`, then `listen` |
| `saytv circle` | send a word without speaking |
| `saytv state` | what the TV shows now |

Words: circle, square, triangle, star, heart, diamond, hexagon · white, red, green, blue, yellow,
orange, purple, pink · "clear". Play/Pause on the Siri Remote shows Help.

## Try it without the TV

`./build.sh`, open `SayTVPreview.app` (same view, in a Mac window), then `saytv --preview listen`.
`SayTVPreview --render "red heart" out.png` draws one 1920×1080 frame to a file.

## Files

`SayTVCore.swift` words → picture, and the HTTP parsing (tested by `saytv-tests.swift`) ·
`SayTVServer.swift` listener + Bonjour · `SayTVView.swift` the picture · `SayTVApp.swift` the app
for tvOS and macOS · `SayTV.xcodeproj` tvOS target · `../bin/saytv` the Mac command.
