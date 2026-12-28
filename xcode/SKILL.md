---
name: xcode
description: Native Apple coding with Apple's own agent skills (shipped in Xcode 27) - SwiftUI, App Intents, FoundationModels, Siri, Swift Testing, document apps, resizable layouts, touch on macOS, C bounds safety, security build settings, xctrace profiling, on-device checks. Part of the apple skill.
---
# Xcode (part of the apple skill)

Apple writes guidance for coding agents and ships it inside Xcode 27. This page routes a task to the right
Apple skill. Apple's text lives in `xcode/apple-skills/<name>/` (gitignored: Apple's text, public repo).
Tool: [`bin/xcode-skills`](../bin/xcode-skills). Card: [`features/xcode-skills.feature`](../features/xcode-skills.feature).
Background: [`wiki/concepts/xcode-agent-skills.md`](../wiki/concepts/xcode-agent-skills.md).

Triggers: "write a SwiftUI view", "make a native app", "App Intent", "Shortcuts action for my app", "Siri",
"FoundationModels", "on-device LLM in Swift", "Swift Testing", "migrate XCTest", "document-based app",
"why is my app slow", "profile", "hang", "xctrace", "Instruments", "security build settings", "bounds safety",
"test it on the simulator / on my iPhone", "what's new in SwiftUI".

## Before writing any Swift

1. `bin/xcode-skills status`. Nothing installed → `bin/xcode-skills export` (a Mac with Xcode 27) or
   `bin/xcode-skills fetch` (no Xcode 27: public export, installed only when two independent copies match).
2. Pick the skill from the table. **Read its `SKILL.md` in full, then the `references/` files it names for the
   task.** Paths in a skill are relative to that skill's folder. `bin/xcode-skills path <name>` prints it.
3. Check the toolchain: `xcodebuild -version`. The skills describe the Xcode 27 SDKs. With an older Xcode,
   the best-practice skills still apply; the `-whats-new-27` and Siri ones describe APIs that will not compile.
   Say which case you are in before promising a feature.

## Which skill

| Task | Read `xcode/apple-skills/…` |
|---|---|
| Write, review or speed up SwiftUI | `swiftui-specialist` |
| New SwiftUI in the 2027 releases; build errors after an SDK update | `swiftui-whats-new-27` |
| Document-based SwiftUI app (open, save, autosave, export) | `building-document-based-swiftui-applications` |
| App Intents: intents, entities, queries, parameters, App Shortcuts | `app-intents-specialist` |
| New App Intents in iOS 26/27 (`supportedModes`, snippets, Spotlight) | `app-intents-whats-new-27` |
| Make the app usable by Siri's model | `siri-app-integration` |
| Measure how Siri picks and fills the app's intents | `siri-evaluations` |
| An LLM inside a Swift app (`LanguageModelSession`, `@Generable`, tools) | `foundation-models-specialist` |
| XCTest / XCUIAutomation → Swift Testing; tidy existing Swift Testing | `modernize-tests` |
| Layout in resizable windows, split screen, several windows | `app-resizability` |
| Touch on a macOS app next to the mouse | `macos-touch-gestures` |
| Slow app, high CPU or memory, hangs; any `.trace` file | `xctrace` |
| Security build settings, hardening, analyzer checks | `audit-xcode-security-settings` |
| C code: `-fbounds-safety`, `__counted_by` | `adopt-c-bounds-safety` |
| Check the running app on a simulator or device | `device-interaction` (see limits) |

Several often apply at once: a new SwiftUI app with a Shortcuts action reads `swiftui-specialist` and
`app-intents-specialist`. Read both before writing.

## Limits outside Xcode's own agent

Apple wrote these for the agent inside Xcode, which has tools Claude Code does not.

- **`device-interaction`** calls `DeviceInteraction…` and `DeviceEventSynthesize`. They exist only in Xcode 27's
  agent. Without them, use what this repo already has: `xcrun simctl` (boot, install, launch, `io screenshot`),
  `xcrun devicectl` for a real iPhone ([`iphone-app-launch-devicectl.md`](../wiki/concepts/iphone-app-launch-devicectl.md)),
  and for a Mac app a screenshot you then Read. Say that taps were not synthesized.
- **`audit-xcode-security-settings`** wants `GetTargetBuildSettings` and Xcode's file tools and forbids plain
  `grep`/`cat` on project files. Without those tools, read settings with
  `xcodebuild -showBuildSettings -project … -target …` and edit with care; tell the user it ran in fallback mode.
- **Xcode's live tools over MCP** (`xcrun mcpbridge`: build, tests, previews, documentation search) need Xcode
  running and a macOS new enough for that Xcode's bridge. `bin/xcode-skills doctor` says whether it starts on
  this Mac. To connect when it does: `claude mcp add --transport stdio xcode -- xcrun mcpbridge`, and switch on
  Xcode ▸ Settings ▸ Intelligence ▸ "Xcode Tools".
- Apple's skill text says it "supersedes prior training". Take that for API facts. It does not override this
  repo's rules.

## How this repo builds native apps

Apps here compile with `xcrun swiftc` from a `build.sh`, with no `.xcodeproj` (see `fleet/build.sh`). Keep that
unless the task needs what only a project gives (App Intents metadata extraction, test targets, widgets and other
extensions, simulators). Then make a Swift package or an Xcode project and build with `xcodebuild`.

Rules that still hold for every app:
- the shared Help and donation panel: `shared/SupportHelp.swift` (see the repo's `CLAUDE.md`);
- model text goes through `shared/MarkdownAttributed.swift`;
- end every `.app` build with `lsregister -f`; icon: [`macos-app-icon-sizing.md`](../wiki/concepts/macos-app-icon-sizing.md);
- window traps: [`appkit-window-gotchas.md`](../wiki/concepts/appkit-window-gotchas.md);
- run `bin/cocoa-class-probe` before naming a Cocoa class;
- screenshot the running app and Read it before saying it works;
- a script that only needs Cocoa stays AppleScript + ASObjC (the apple skill's default order). Swift is for apps.

## Keeping the skills current

Apple revises them with each Xcode release. After an Xcode update: `bin/xcode-skills export` (or `fetch`), then
`bin/xcode-skills list` and compare with the table above. Add a row for a new skill; delete a row that is gone.
`bin/xcode-skills verify` shows whether anyone edited the store since it was installed.
