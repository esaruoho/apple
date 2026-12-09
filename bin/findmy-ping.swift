// findmy-ping — make a device in Find My.app play its sound, via the Accessibility API.
//
// Find My has no AppleScript dictionary and no URL for a device, but its SwiftUI tree is
// fully exposed to AX. System Events walks that tree one Apple Event per element and is
// slow enough to CRASH Find My (2026-12-09: two FindMy .ips reports from a deep walk), so
// we talk AXUIElement directly: the whole tree reads in ~0.1 s.
//
// The flow (each step polls, bounded, for the element to appear):
//   1. Devices tab      AXRadioButton  desc == "Devices"
//   2. the device row   AXStaticText   desc == "<name>" or starts "<name>,"
//   3. More Info        AXButton       desc == "More Info"
//   4. Play Sound       AXButton       desc starts "Play Sound,"   (e.g. "Play Sound,Off")
//
// SAFETY: the info panel's Play Sound, Erase This Device and Remove This Device buttons all
// share identifier FMPlatterButton. We match ONLY on the exact labels above, so nothing else
// can ever be pressed. Any missing step aborts with exit 3; nothing is guessed.
//
// Usage: findmy-ping <device name> [--dry-run]     (--dry-run stops before step 4)
// FEATURE-CARD >> features/find-my.feature
import Cocoa
import ApplicationServices

let args = CommandLine.arguments.dropFirst()
guard let name = args.first(where: { !$0.hasPrefix("--") }) else {
    FileHandle.standardError.write("usage: findmy-ping <device name> [--dry-run]\n".data(using: .utf8)!); exit(2)
}
let dryRun = args.contains("--dry-run")

if !AXIsProcessTrusted() {
    print("findmy-ping: this terminal/app lacks Accessibility permission (System Settings ▸ Privacy & Security ▸ Accessibility)"); exit(4)
}

func app() -> NSRunningApplication? {
    NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.findmy").first
}
if app() == nil {
    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/FindMy.app"))
}
var running: NSRunningApplication?
for _ in 0..<50 { running = app(); if running != nil { break }; usleep(200_000) }
guard let fm = running else { print("findmy-ping: Find My did not start"); exit(1) }
fm.activate()
let root = AXUIElementCreateApplication(fm.processIdentifier)
AXUIElementSetMessagingTimeout(root, 2.0)

func attr(_ e: AXUIElement, _ a: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
}
func find(_ e: AXUIElement, depth: Int = 0, _ match: (String, String) -> Bool) -> AXUIElement? {
    if depth > 16 { return nil }
    let role = attr(e, "AXRole") as? String ?? ""
    let desc = attr(e, "AXDescription") as? String ?? ""
    if match(role, desc) { return e }
    for c in (attr(e, "AXChildren") as? [AXUIElement]) ?? [] {
        if let f = find(c, depth: depth + 1, match) { return f }
    }
    return nil
}
func waitFor(_ what: String, seconds: Double = 8, _ match: @escaping (String, String) -> Bool) -> AXUIElement {
    let deadline = Date().addingTimeInterval(seconds)
    while Date() < deadline {
        if let e = find(root, match) { return e }
        usleep(250_000)
    }
    print("findmy-ping: couldn't find \(what) — nothing pressed past this point"); exit(3)
}
func press(_ e: AXUIElement, _ what: String) {
    let r = AXUIElementPerformAction(e, "AXPress" as CFString)
    if r != .success { print("findmy-ping: pressing \(what) failed (AXError \(r.rawValue))"); exit(3) }
    usleep(400_000)
}

// An open device popover (from a previous run) hides the tab bar. Dismiss it first:
// AXCancel on the popover, else press the PopoverDismissRegion. Bounded; never a button.
func byIdentifier(_ e: AXUIElement, _ id: String, _ d: Int = 0) -> AXUIElement? {
    if d > 8 { return nil }
    if (attr(e, "AXIdentifier") as? String) == id { return e }
    for c in (attr(e, "AXChildren") as? [AXUIElement]) ?? [] { if let f = byIdentifier(c, id, d + 1) { return f } }
    return nil
}
for _ in 0..<6 {
    guard let pop = find(root, { r, _ in r == "AXPopover" }) else { break }
    _ = AXUIElementPerformAction(pop, "AXCancel" as CFString)
    usleep(400_000)
    if find(root, { r, _ in r == "AXPopover" }) != nil, let region = byIdentifier(root, "PopoverDismissRegion") {
        _ = AXUIElementPerformAction(region, "AXPress" as CFString)
        usleep(400_000)
    }
}

press(waitFor("the Devices tab", seconds: 10) { $0 == "AXRadioButton" && $1 == "Devices" }, "Devices tab")
press(waitFor("device '\(name)'") { $0 == "AXStaticText" && ($1 == name || $1.hasPrefix(name + ",")) }, name)
press(waitFor("the More Info button") { $0 == "AXButton" && $1 == "More Info" }, "More Info")
// The open panel must be THIS device's (its PrimaryLabel) — never press a stale panel's
// Play Sound, which would ring the wrong phone.
let deadline = Date().addingTimeInterval(8)
while (byIdentifier(root, "PrimaryLabel").flatMap { attr($0, "AXDescription") as? String }) != name {
    if Date() > deadline { print("findmy-ping: the open panel isn't '\(name)' — not pressing Play Sound"); exit(3) }
    usleep(250_000)
}
let sound = waitFor("the Play Sound button") { $0 == "AXButton" && $1.hasPrefix("Play Sound,") }
if dryRun { print("findmy-ping: dry run — Play Sound found for \(name), not pressed"); exit(0) }
press(sound, "Play Sound")
usleep(800_000)
let after = attr(sound, "AXDescription") as? String ?? "?"
print("findmy-ping: Play Sound pressed for \(name)  (button now: \(after))")
