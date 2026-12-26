# Apple Repo — Claude Code Instructions

Project-specific instructions for sessions in `/Users/esaruoho/work/apple/`. **Skill loader is `skill.md`**; **wiki index is `wiki/INDEX.md`**; **rules from `~/.claude/CLAUDE.md`** also apply.

---

## 🔴🔴🔴 GROUND RULE: NEVER USE NOHUP. NEVER USE A DAEMON. ALWAYS USE CLOUDCITY-BOOT.app + SYSTEMS.yaml 🔴🔴🔴

**On the Mac Mini (`cloudcity`), the ONLY acceptable way to RUN any long-lived process is Cloudcity-Boot.app driven by `systems.yaml` (`convey/systems.yaml`).**

- **NEVER** `nohup` anything — not a worker (e.g. `fm-worker`/`fm-service`), not a daemon, not a "bounded probe," not as a `timeout` substitute. macOS lacking `timeout` is NOT an excuse.
- **NEVER** start a background daemon, `launchd`/LaunchAgent, SSH-launched `&` process, or any "leave it running" process. SSH-launched daemons don't persist — proof it's the wrong tool.
- **ALWAYS** run via **Cloudcity-Boot.app** (visible iTerm panes, crash-only `while-true` wrappers + guardians) generated from **`systems.yaml`**. Add/change a service: edit `systems.yaml`, regenerate/edit the applet, restart via **`!pk cloudcity restart`** (Discord / file-drop `~/work/comms/queue/pakettibot-inbox/`). Never `open Cloudcity-Boot.app` over SSH. Restart a wedged worker the same way — let Boot relaunch its pane.
- **Acceptable Mini commands are exactly two kinds:** (1) Cloudcity-Boot + `systems.yaml` to run/restart; (2) client calls + read-only inspection (`fm-submit`, `convey`, `cat`, `ls`, `ps`, `git -C <abs>`) — **no `&`, no `nohup`**; bound any probe *inside the process* (`asyncio.wait_for`), never a backgrounded killer loop.

**Why (2026-06-12):** while debugging wedged FM I repeatedly `nohup`'d `fm-worker`/`fm-service` and bounded read-only probes with `nohup … & kill`. Robust wins over brittle. Companions: `~/.claude/CLAUDE.md`, `comms/CLAUDE.md`, `convey/CLAUDE.md`, `~/.claude/skills/cloudcity/skill.md`.

## 🔴 GROUND RULE: EVERY APP SHIPS THE SHARED HELP + DONATE PANEL

**Every Apple-native app we make — Guidance, Fleet, Converse, Recburn, AppleToolbox, and every future one — ships the SAME Help, which is the SAME set of ways to donate to Esa.** Do not write a per-app Help or per-app donation list. There is one component and one canonical link list.

- **Component:** `shared/SupportHelp.swift` — `SupportLinks` (the ONE donation list), `AppHelpView(appName:tagline:usage:note:)`, `SupportEsaView`, `AppHelpCommand(appName:)`, and `Notification.Name.showAppHelp`. Change the donation methods HERE, once — never fork them into an app.
- **Canonical donation links** (verified from `rbi-esa.md` + Paketti promo notes; do not invent others): GitHub Sponsors, PayPal, Ko-fi, Patreon, Buy Me a Coffee, Paketti/Gumroad, Lackluster Bandcamp, HLER Bandcamp.
- **Wire-in recipe (3 steps) for any SwiftUI app:**
  1. `build.sh`: compile the shared file → `xcrun swiftc … YourApp.swift ../shared/SupportHelp.swift …`
  2. App scene: `.commands { AppHelpCommand(appName: "YourApp") }` (gives a working Help ▸ YourApp Help + ⌘?, replacing the broken default).
  3. Root view: `@State private var showHelp = false`; a `?` toolbar button with `.popover(isPresented: $showHelp) { AppHelpView(appName: "YourApp", tagline: "…", usage: […], note: …) }`; and `.onReceive(NotificationCenter.default.publisher(for: .showAppHelp)) { _ in showHelp = true }` so the menu item and the button open the same panel.
- **Reference implementations:** `guidance/Guidance.swift` and `fleet/Fleet.swift` (both wired 2026-07-05).
- Established 2026-07-05 at Esa's instruction: *"make this a global Help. from now on, every app we make … they all have the same Help → i.e. same method of donating."*

## 🔴 "restore" = bring back the Claude sessions after a restart (HID Stall)

When Esa boots the apple skill in this repo after a restart / freeze and says **"restore"**:
run `bin/session-checkpoint restore --dry-run`, then `bin/session-checkpoint restore`, then verify with
`--dry-run` that it says "0 to restore". `restore` finishes by running `sestit` itself (names the
Terminal tabs after their sessions); if its output says some sessions weren't up yet, run `bin/sestit` again. It reopens every session (Claude, Antigravity/agy, Codex, Gemini, Copilot, aider, opencode) from the last snapshot taken BEFORE this
boot (Terminal.app or iTerm2). **Several reboots in a row** leave
that last snapshot nearly empty, so "0 to restore" can be wrong: look for a fuller one in `~/.claude/checkpoints/`
and use `restore --from <file> --limit 1`, then `restore --from <file>`. Snapshots are saved automatically by a Stop hook in `~/.claude/settings.json`
after every Claude reply. Background: `wiki/concepts/windowserver-watchdog-logout.md` ("the HID Stall").

**"mac stalled again" / "stalled again"** → run `bin/session-checkpoint stalled`. It decides for itself:
sessions from before the restart are missing → it restores them (same as "restore"); everything is still
running (the 10 s wobble, before a crash) → it records all terminals right now. Report which branch ran.

**Restore rules (learned 2026-12-10, see the wiki page's "Stuck-menu incident"):** sessions reopen
in the app they ran in (Terminal stays Terminal), with `TERM=xterm-256color` and no `COLORTERM`
(truecolor garbles Terminal.app). Restore ONE session first, screenshot + Read it, then the rest.
If it breaks right after your action, suspect your action, not WindowServer.

## 🔴 RULE: LaTeX is formatted exactly like Markdown, on EVERY surface that shows model text

A model reply never reaches a human with raw `\frac`, `\( … \)`, `\[ … \]`, `$$ … $$` or math `$x^2$` in it, just as it never shows raw `**bold**`. This applies everywhere a reply is shown or delivered: Apple Notes `#tag` replies, `fm-*` / `fm-chat` / PCC / MLX terminal output, spoken text (`say`), Discord/iMessage, email, convey chat (TUI + web), and any new tool. **Wire it in the same motion as the surface, never as a later fix.**

One converter per runtime. Reuse it; don't write another:

| Runtime | Converter | Tests |
|---|---|---|
| Python / shell (Notes, fm-*, PCC, say) | `~/work/apple/bin/latex2unicode` (`convert()`, or pipe through it); `fm_render.py` already applies it in `md_to_ansi` / `md_to_plain` / `emit_reply` | `~/work/apple/bin/test-latex2unicode` |
| Email HTML | `~/work/apple/shared/format_email.py` (`LatexHTML`) | — |
| Swift apps | `~/work/apple/shared/MarkdownAttributed.swift` | `test-markdown-attributed.sh` |
| Node (convey chat TUI + web) | `~/work/convey/chat/lib/latex-math.mjs` (served to the browser as `/vendor/latex-math.mjs`) | `cd ~/work/convey/chat && npm test` |

The expected outputs are shared (`CHAT_BOOTSTRAP_claude.md` §5 table):
- **Readability:** `\cos(\phi)` → `cos(φ)`; `S\sin\phi` → `S sin φ`; `V_0` → `V₀`; `\frac{\sqrt2}{2}` → `√2/2`; `\hat H` → `Ĥ`; `\mathbb R` → `ℝ`.
- **Layout:** display math inside a list item stays in the item.
- **Left alone:** currency (`$50 and $100`) and raw TeX inside code blocks stay untouched.
- **Unknown commands:** stay visible (`\foo`), never silently mangled.

When a case is wrong, fix the converter and add the case to its test.

---

## Session start

On the first turn in this repo, invoke the `apple` skill via the Skill tool before responding.

When the user says *"what's left"* / *"continue"* / *"boot up Apple skill"*: read the `🎯 Action queue` section at the top of `TODO.md`, separate items blocked-on-physical-action from items pickable unattended, surface those. Don't dump the whole TODO.md.

## Active work fronts (state as of 2026-05-07)

- **Sal archive recovery** — 235 of 359 download/media targets recovered, 3 dead URLs remaining. Sal replied 2026-04-03; hidden `dictationcommands/` subsite mirrored; CitrusPeel255.zip recovered.
- **Sal interview/article discovery** — `bin/sal-discover-interviews.py` probes 17 sources; pass 2 found 159 hits (16 YouTube interviews, 24 Apple Podcasts episodes, 75 cmddconf.com Wayback snapshots).
- **Transcription pipeline** — Track A: `bin/sal-transcribe-youtube.sh` submits via `whisp-submit`. Track B: `bin/sal-resolve-podcast-mp3s.py` resolves Apple Podcasts → MP3 → `bin/sal-transcribe-podcasts.sh`. Runbook: `analysis/sal/transcription-pipeline.md`. Trigger: `!pk cloudcity bash <script>` from Discord.

## Commit + push policy

- Commit logical groupings, not all-at-once dumps.
- Push immediately after committing — don't accumulate unpushed commits.
- HEREDOC commit messages for clean multi-paragraph wording.
- Always include `Co-Authored-By: Claude Opus 4.7 (1M context) <noreply@anthropic.com>`.

## Public/private split (see `.gitignore`)

- **Public:** code, indexes, correspondence, HTML mirrors, ZIPs under 100 MB, transcripts (text).
- **Private (gitignored):** `*.mp4`/`*.m4v`/`*.mov`/`*.mp3`/`*.m4a` under `sources/sal/**`, three oversized zips (AUTOWKSHP-03-Leader, EPUB-Demo-Kit-Lg, movies-from-dictations-comannds), `wiki/entities/bash-aliases.md`, `whiteboards/`, `icons/`, `__pycache__/`, GitHub Watcher runtime data, exporter runtime caches.

User declined git-lfs. Local-only preservation continues; transcripts go to GitHub.

## CloudcityMacMini infrastructure

- Always-on server. PakettiBot runs there via Cloudcity-Boot.app.
- Cloudcity agent at `~/work/pakettibot-agent/src/agents/cloudcity.js` runs Claude Code locally on the Mac Mini — no SSH needed.
- Whisp CLI: `~/work/whisp/whisp` (local files); whisp-worker daemon: `~/work/whisp-transcripts/whisp-worker` (YouTube queue).
- **File-drop bridge:** write `<command>` text into `~/work/comms/queue/pakettibot-inbox/<name>.cmd` — pakettibot processes it as if `!pk <command>` was typed in Discord. Output: `pakettibot-outbox/`.

<!-- BEGIN CONVEY-SELFMODEL (generated by `convey selfmodel` — DO NOT EDIT BY HAND) -->
### Known verbs (142) — extend one of these; do NOT invent a new mechanism

_Auto-generated from `cli.py` by `convey selfmodel`. `convey <verb> -h` for detail; full verb + principle tables live in the convey skill. If your task isn't a verb below, grep `cli.py` for the nearest `cmd_` and read its module before adding anything._

`_await-answer` · `adjust` · `aimeat-push` · `aimeat-watch` · `ask` · `atlas` · `av` · `backlink` · `bandcamp` · `bearden` · `belt` · `bind` · `blog` · `bluefield` · `book` · `bootstrap` · `brain` · `bundle` · `canvas` · `changed` · `chatgpt` · `cite` · `clarify` · `claude` · `clippage` · `comments` · `commit` · `continue` · `converse` · `dataset` · `demos-index` · `deploy` · `describe` · `digest` · `dissect` · `doc` · `done` · `dreamgraph` · `drop` · `eftv` · `eli` · `email-transcript` · `envoy` · `espacenet` · `facebook` · `finances` · `fleet` · `fleet-publish` · `flip` · `forum` · `gemini` · `generate-boot` · `graph` · `grok` · `heal` · `hooks` · `ideas` · `import` · `ingest` · `instagram` · `install` · `isolate` · `jobs` · `jukebox` · `karaoke` · `kb` · `keep` · `kindle` · `ledger` · `lesson` · `matkalasku` · `mirror` · `molecule` · `mosaic` · `narrate` · `needs-analysis-ledger` · `new` · `ocr` · `ocr-bump` · `ocr-collect` · `ocr-rescue` · `ocr-submit` · `ocr-watch` · `okf` · `oracle` · `paper` · `patent` · `patreon` · `peer` · `person` · `postvideo` · `priorart` · `prism` · `process` · `publish` · `react` · `read` · `recall` · `relay` · `renoise-space` · `resume` · `review` · `roadmap` · `roster` · `rotate` · `roundtable` · `route` · `rss` · `run` · `sandbox` · `say` · `scaff` · `scihub` · `scp` · `scribe` · `selfmodel` · `sentencecloud` · `serve` · `sessions` · `soft` · `speakcloud` · `status` · `stronger` · `substack` · `survey` · `tagsweep` · `talk` · `tapestry` · `thread` · `train` · `transclude` · `transcript` · `treat` · `trustee` · `verify` · `versus` · `video` · `vk` · `wiki-publish` · `wordcloud` · `worker` · `writings`

<!-- END CONVEY-SELFMODEL -->
