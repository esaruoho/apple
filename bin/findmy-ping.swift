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
//        findmy-ping --list                          (print the Devices tab names)
// FEATURE-CARD >> features/find-my.feature
import Cocoa
import ApplicationServices

let args = CommandLine.arguments.dropFirst()
let listMode = args.contains("--list")
let name = args.first(where: { !$0.hasPrefix("--") }) ?? ""
if name.isEmpty && !listMode {
    FileHandle.standardError.write("usage: findmy-ping <device name> [--dry-run] | --list\n".data(using: .utf8)!); exit(2)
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
func dismissPopover() { for _ in 0..<6 {
    guard let pop = find(root, { r, _ in r == "AXPopover" }) else { break }
    _ = AXUIElementPerformAction(pop, "AXCancel" as CFString)
    usleep(400_000)
    if find(root, { r, _ in r == "AXPopover" }) != nil, let region = byIdentifier(root, "PopoverDismissRegion") {
        _ = AXUIElementPerformAction(region, "AXPress" as CFString)
        usleep(400_000)
    }
} }

func panelTitle() -> String? { byIdentifier(root, "PrimaryLabel").flatMap { attr($0, "AXDescription") as? String } }

if listMode {   // print every device row's name (text before the first ", "), one per line
    dismissPopover()
    press(waitFor("the Devices tab", seconds: 10) { $0 == "AXRadioButton" && $1 == "Devices" }, "Devices tab")
    usleep(800_000)
    var names: [String] = []
    func collect(_ e: AXUIElement, _ d: Int) { if d > 12 { return }
        if (attr(e, "AXRole") as? String) == "AXStaticText", (attr(e, "AXIdentifier") as? String) == "HomeElementCell",
           let desc = attr(e, "AXDescription") as? String {
            let n = desc.components(separatedBy: ", ").first ?? desc
            if !names.contains(n) { names.append(n) } }
        for c in (attr(e, "AXChildren") as? [AXUIElement]) ?? [] { collect(c, d + 1) } }
    collect(root, 0)
    names.forEach { print($0) }
    exit(names.isEmpty ? 3 : 0)
}

// Up to two attempts: switching from another device's panel can swallow the first row press.
// Up to three attempts at steps 1–4: switching from another device's panel, or a slow redraw,
// can swallow a press. A step that's still missing on the LAST attempt aborts (exit 3).
func tryFind(_ seconds: Double, _ match: @escaping (String, String) -> Bool) -> AXUIElement? {
    let deadline = Date().addingTimeInterval(seconds)
    while Date() < deadline { if let e = find(root, match) { return e }; usleep(250_000) }
    return nil
}
var lastMiss = ""
var landed = false
for _ in 1...3 {
    dismissPopover()
    guard let tab = tryFind(10, { $0 == "AXRadioButton" && $1 == "Devices" }) else { lastMiss = "the Devices tab"; continue }
    press(tab, "Devices tab")
    guard let row = tryFind(8, { $0 == "AXStaticText" && ($1 == name || $1.hasPrefix(name + ",")) }) else { lastMiss = "device '\(name)'"; continue }
    press(row, name)
    guard let info = tryFind(6, { $0 == "AXButton" && $1 == "More Info" }) else { lastMiss = "the More Info button"; continue }
    press(info, "More Info")
    // The open panel must be THIS device's (its PrimaryLabel) — never press a stale panel's
    // Play Sound, which would sound the wrong phone.
    let deadline = Date().addingTimeInterval(5)
    while panelTitle() != name && Date() < deadline { usleep(250_000) }
    if panelTitle() == name { landed = true; break }
    lastMiss = "an info panel titled '\(name)'"
}
if !landed { print("findmy-ping: couldn't find \(lastMiss) after 3 tries — not pressing Play Sound"); exit(3) }
let sound = waitFor("the Play Sound button") { $0 == "AXButton" && $1.hasPrefix("Play Sound,") }
if dryRun { print("findmy-ping: dry run — Play Sound found for \(name), not pressed"); exit(0) }
press(sound, "Play Sound")
usleep(800_000)
let after = attr(sound, "AXDescription") as? String ?? "?"
print("findmy-ping: Play Sound pressed for \(name)  (button now: \(after))")
