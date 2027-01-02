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

## Pictures
Say "draw a fox in the snow" or "piirrä kettu lumessa" (or `saytv draw a fox in the snow`) and the Mac
generates a picture with Apple's Image Playground, in a few seconds. It needs Apple Intelligence switched
on, and the SayTV window in front. The generator reads English: Finnish picture words are swapped from a
built-in list, and SayTV learns the ones it lacks (next section). The picture stays on the Mac; a SayTV app on an
Apple TV gets the words only.

## It learns
A Finnish picture sentence with a word SayTV does not know is sent to Apple's PCC model through the Mini. The
answer comes in 2 to 4 seconds and is remembered, the sentence and each new word, so next time it needs nobody.
Whatever goes wrong is logged: unknown words, a picture that failed, the Mini not answering, a "piirrä" it
misheard. Unanswered sentences are asked again later. If the Mini is away, SayTV draws with the words it has.

    saytv learn                        what it learned, what went wrong, what needs you
    saytv fix "siiliä" = "hedgehog"    your word is final (a word or a whole sentence)
    saytv forget siiliä

## Boards

Say "boards zirbes gravity" (or "taulut …", or type it, or `saytv boards zirbes gravity`) and the
window shows that set of whiteboards, one picture at a time. "next" / "seuraava", "back" /
"takaisin", "first", "last" turn the pages. A shape, a story word or "clear" closes the set.
The name does not have to be exact: the set whose folder name shares most words wins, and a word
cut short still counts. `curl 'localhost:8765/decks?q=tesla'` lists what a name would find.

A set is any folder of pictures directly inside `~/work/merlib-dump/articles/boards`, this repo's
`whiteboards/`, or a folder listed in `~/Library/Application Support/SayTV/decks.txt` (one per line).

## 8-bit rooms

`convey 8bit` draws a pixel room about a file, a folder or a topic and saves it as `<name>.8bit.png`
beside what it drew from. SayTV shows those and can ask for new ones:

- "8 bit keelynet" (or "eight bit …", "kahdeksan bittinen …", typed, or `saytv 8bit keelynet`) shows the
  rooms whose name fits, best first; "next" goes on to the others. "8 bit" alone shows all, newest first.
- "make an 8 bit of rain falling on earth" ("tee …", "new …") has `convey 8bit` draw a new room. The wait
  is on screen at once and the room replaces it when it is ready. New rooms are kept in
  `~/Library/Application Support/SayTV/8bit/`. This is the one thing in SayTV that leaves the Mac: convey
  sends the topic to Gemini. Nothing is drawn unless you say "make".

The rooms are looked up all over `~/work` in the background (the first look takes most of a minute, after
that the list in `SayTV/8bit-index.txt` is used and refreshed). `curl 'localhost:8765/rooms?q=tesla'` lists
what a name would find. The app starts `convey` through a login shell, so it needs `convey` to work in Terminal.

A name on its own works too when typed: type "zirbes" or "lloyd zirbes" and its boards open, with no
"boards" before it (said aloud it needs "boards", or any talk in the room would open boards). This holds when a word of the line is a whole word of a set's name and the line asks for no
drawing; "draw zirbes" still draws.

## The trail: where you went

SayTV records every branch: from this board, to this marked part, to these quotes, to this page, on to
those boards. Each step is a line in the day's file (`~/Library/Application Support/SayTV/trails/`) and
says which step it came from. `saytv trail` prints today as a tree.

The graph page at the desk (`convey present --graph`) writes in the same file. Its **Trails** button lists what was
begun here, and goes on with it there. The other way: say "go on from the desk" ("jatka pöydältä"), and SayTV opens
the page or the boards that were last open at the desk. **Show on the TV** on a page there opens it here at once.

A page you open is also handed to the Xanadu archive (`saytv/trail_xanadu.py`, this Mac only): the
passage joins a Xanadu trail named "SayTV · <the board set you started from>", and gets a remark, signed
SayTV, saying which board, which picture and which marked words led to it. So the archive's own
`passage` shows how its passages were reached from the boards. Quotes you only step past are in SayTV's
file but are not put in Xanadu.

## Zoom

With a board or an 8-bit room on screen, drag across a part of it. A gold frame marks it. Say "zoom"
("lähennä"), press space, or press the gold button under the frame. SayTV reads the words in the marked part (Apple's
Vision, on this Mac) and asks the Xanadu archive of verified quotations about them
(`~/work/xanadu/mentors/xanadu_mcp.py --call ask`, the same question its MCP server answers; on this Mac).

**The quotes, one at a time, large.** The screen shows one quotation big enough to read across the room,
with who said it and its number. → and ← (or "next" / "previous", or "quote three") go through them.
The marked part is small at the top left; other board sets that share its rarer words are at the bottom
left (say a number or click one to open it). The set you pick opens with the other related sets after it,
so "next" keeps going through everything that was found, and Esc comes back to the zoom screen.

**Side by side:** two or three quotes can stand next to each other as columns. Press 1, 2 or 3 at the
bottom right of the zoom screen, or say "three columns" ("kaksi palstaa"). The choice is kept. The quote
with the gold line over it is the current one: → ← move it, ↩ opens its page, and a click on any column
opens that one.

**The page around a quote:** ↩, a click, or "the whole page" ("koko sivu"). The words stand white in the
text before and after them, with the source, every file they stand in, their place in that person's
ledger, and similar wording from others (Xanadu's `passage` and `look`). There → ← still go to the next
and previous found quote, ↑ ↓ walk the ledger.

**Whiteboards from a passage:** the page shows the board sets of that person (Whittaker's, on a Whittaker
passage) and those about its words, in a row above the footer. Click one or say its number; the others
follow it with "next", and Esc comes back to the passage.

**Esc** goes back one level: page → quote → the board with its gold frame → the plain board. The ✕ at the
top right closes zoom too. While zoom is open the arrows and Esc always belong to it, even when the
typing line has the cursor or has words in it.

The marked part is shown large and at once, and the archive answers in well under a second: SayTV keeps
the Xanadu server running beside it (`XanaduServer` in `SayTVZoom.swift`, started when SayTV opens,
stopped when it quits; on this Mac only).

**Ask Gemini** (the button at the top right, or "ask gemini", or `saytv ask gemini`): Gemini looks at the
marked picture and its words, says in a sentence or two what it claims, writes three search questions,
the archive answers them, and Gemini puts the passages that really bear on the claim first, each with a
line on why. The quotations still come from the archive, word for word. This is the one part of zoom
that leaves the Mac: the marked picture, its words and the candidate passages go to Google. It only
happens when you ask. Helper: `saytv/zoom_gemini.py`; it uses the key `convey 8bit` uses.

**Keys everywhere:** → and ← turn the page wherever "next" and "back" would (boards, rooms, a programme,
the story). With nothing marked, "zoom" reads the whole board; "zoom into lloyd zirbes" asks with those
words. Maths in a quote is shown as readable signs (f₀, c², R/2f₀L). `curl 'localhost:8765/zoom'` gives
what was found as text.

## Programmes

A programme is a saved running order: boards, 8-bit rooms, story scenes, drawn pictures and shapes, one
after the other. Say "programme demo" ("ohjelma demo") to start it. "next" and "back" walk through it. A set
of boards turns its own pages first and hands over to the next step after its last page. The corner shows
the name and "2 / 4". "clear" ends it.

Build one by voice: put something on the screen and say "add this to programme demo" ("lisää tämä ohjelmaan
demo"). Or write it: `~/Library/Application Support/SayTV/programmes/demo.txt`, one line per step, each line
something you could say to SayTV (`#` starts a comment):

    earth
    boards zirbes-gravity
    8 bit KeelyNET Databank
    draw a fox in the snow
    red star

`saytv programmes` lists them and says which one is on.

## The story

Say "earth" (or "maapallo") and the window becomes a story in ten scenes: the planet, its
atmosphere, rain, a storm cloud, lightning around the world, lightning measured over Finland,
the two roads of electricity, crossing water veins, one raindrop followed from the cloud to
the ground, and a glass of water you stir. Each scene shows the word that opens the next one,
in English and in Finnish. Any scene word jumps straight there:

    earth · atmosphere · rain · cloud · lightning · Finland · electricity · earthquake · drop · swirl
    maapallo · ilmakehä · sade · pilvi · salama · Suomi · sähkö · maanjäristys · pisara · pyörre

"next" / "seuraava" and "back" / "takaisin" move one scene. In the last scene "swirl" / "pyörre"
stirs the water, again each time you say it. A shape, a colour word or "clear" leaves the story.
Typing and `saytv rain` work the same way. "draw a cloud" is still a picture, not the cloud scene.

The story is a web page (three.js) in `stories/earth/`. That folder is not in git: it is copied
from the page's own home (the "This is planet Earth" board), and `build.sh` puts whatever is in
`stories/` into the app. Without it the app says the story is missing and everything else works.
On an Apple TV the story arrives over AirPlay (`saytv go`); the app on the TV itself cannot play it.

Drag across the globe to turn it, in the scenes that show the whole Earth. The story takes the mouse but
never the keyboard: the typing line keeps it.

## Typing
The line at the bottom of the Mac window takes the same words, typed, in English or Finnish. A shape or
a flag stays one; anything else ("kettu lumessa") is drawn as a picture. `saytv type …` does the same.

## Two colours
"sininen ja punainen kolmio" / "red and yellow star" gives a shape that is half one colour, half the other.

## Listening
The Mac listens all the time and follows the language you speak: a sentence it did not understand in
English is tried again in Finnish, and the other way round. The badge in the corner shows the language,
a level dot and the words as they arrive. `saytv log` prints what it heard and what it made of it.

## Commands

| Command | What it does |
|---|---|
| `saytv` / `saytv --help` | open SayTV on the Mac / list every command |
| `saytv go` / `saytv off` | on the Apple TV / off it |
| `saytv tvs` | AirPlay receivers in reach |
| `saytv blue heart` | send words without speaking |
| `saytv lang fi` | listening language |
| `saytv state` · `saytv status` | what is shown · whether it is listening |

First run: macOS asks once for Microphone and Speech Recognition (for SayTV), and the program
that runs `saytv go` needs Accessibility (it presses Screen Mirroring in Control Centre, because
Apple offers no command for that).

## On the iPhone

`bin/build-saytv-iphone-shortcut.py` makes `shortcuts/iphone/SayTV.shortcut`. Open it on the phone, add it, run it,
pick Suomi or English, say "piirrä kettu lumessa". The phone hears it, Private Cloud Compute turns it into English, Image Playground draws it.
No Mac is needed. The import preview may say "Unknown Action"; add it anyway, it is fine once added. It draws pictures only (no shapes or flags) and does not learn.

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

- `SayTVDecks.swift`: finds the board sets and shows one picture (Mac only). Words and name matching: `SayDeck` in `SayTVCore.swift`.
- `SayTVStory.swift`: the story's web view and how words reach it (Mac only). Scene words: `SayStory` in `SayTVCore.swift`.

`SayTVCore.swift` words → picture, flags, HTTP parsing (tested by `saytv-tests.swift`) ·
`SayTVView.swift` the picture, the Mac's listening and its move to the TV screen ·
`SayTVLearning.swift` what it learns and logs · `SayTVServer.swift` the listener · `SayTVApp.swift` the app for macOS and tvOS ·
`airplay.applescript` Screen Mirroring on/off · `build.sh` · `../bin/saytv` the command.
`SayTV --render "red heart" out.png` draws one 1920×1080 frame to a file.
