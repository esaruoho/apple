# SayTV

Say a word, the screen draws it. "Circle" → a circle, "punainen tähti" → a red star, "suomi" → 🇫🇮.
On the Mac, and on any Apple TV.

Report card: [`../features/saytv.feature`](../features/saytv.feature) · wiki: [`../wiki/entities/saytv.md`](../wiki/entities/saytv.md)

## The button

```
saytv go
```

Opens `SayTV.app` on the Mac, connects the Apple TV over AirPlay (this wakes the TV), makes it a
separate display and puts the SayTV window on it, full screen. About 11 seconds. Then talk.
`saytv off` takes it off the TV. Put `saytv go` on the hardware button.

Nothing is installed on the TV, so it works with any Apple TV on whatever network the Mac is on.
With several Apple TVs in reach it takes the first one Control Centre lists.

## Words

| | English | Finnish |
|---|---|---|
| Shapes | circle, square, triangle, star, heart, diamond, hexagon | ympyrä, neliö, kolmio, tähti, sydän, timantti, kuusikulmio |
| Colours | white, red, green, blue, yellow, orange, purple, pink | valkoinen, punainen, vihreä, sininen, keltainen, oranssi, violetti, pinkki |
| Empty | clear | tyhjennä |
| Flags | Finland, English, Sweden, Germany, France, Japan… | suomi, englanti, ruotsi, saksa, ranska, japani… |

What was heard is written under the picture, as large as the screen allows.

The Mac listens in **one language at a time** (macOS runs one on-device recognition at a time).
Say "Finnish" or "englanti" to switch (the flag shows), or `saytv lang fi` / `saytv lang en`.
The choice is remembered.

## Commands

| Command | What it does |
|---|---|
| `saytv go` / `saytv off` | on the Apple TV / off it |
| `saytv tvs` | AirPlay receivers in reach |
| `saytv blue heart` | send words without speaking |
| `saytv lang fi` | listening language |
| `saytv state` · `saytv status` | what is shown · whether it is listening |

First run: macOS asks once for Microphone and Speech Recognition (for SayTV), and the program
that runs `saytv go` needs Accessibility (it presses Screen Mirroring in Control Centre, because
Apple offers no command for that).

## The other route: an app on the Apple TV itself

The same Swift files build a tvOS app (`SayTV.xcodeproj`). It needs no Mac screen sharing, but:
a TV app gets no microphone, so the Mac still hears the word and sends it
(`http://<tv>:8765/say?text=…`, found by Bonjour `_saytv._tcp`); and each Apple TV must be paired
with Xcode once before the app can be installed on it.

1. Apple TV: **Settings ▸ Remotes and Devices ▸ Remote App and Devices**. Leave it open.
2. Mac: **Xcode ▸ Window ▸ Devices and Simulators** ▸ the TV ▸ **Pair**, type the code from the TV.
3. `saytv install`, then `saytv launch`; `saytv --tv circle` sends a word to it.

Not yet run on a real Apple TV.

## Files

`SayTVCore.swift` words → picture, flags, HTTP parsing (tested by `saytv-tests.swift`) ·
`SayTVView.swift` the picture, the Mac's listening and its move to the TV screen ·
`SayTVServer.swift` the listener · `SayTVApp.swift` the app for macOS and tvOS ·
`airplay.applescript` Screen Mirroring on/off · `build.sh` · `../bin/saytv` the command.
`SayTV --render "red heart" out.png` draws one 1920×1080 frame to a file.
