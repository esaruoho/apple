// Canvas — an empty screen, and a search box that brings ONE window onto it.
//
// How: a plain dark window (the curtain) covers each display and sits directly beneath the window you are in.
// Each display has its own curtain and its own window: what you do on the laptop leaves the TV alone.
// A display in full screen has nothing to hide, so it gets no curtain.
// Go to another window in any way (Cmd-Tab, Dock, Cmd-`, the search box) and the curtain moves beneath that one.
// Nothing is closed, minimised, hidden or moved. Quit, or "show everything", removes the curtain.
//
// Search is bin/canvas (Python, findterm's matcher), kept running as a child; it ends when this app ends.
// Page: wiki/concepts/canvas.md   Card: features/canvas.feature
import AppKit
import ApplicationServices
import Carbon.HIToolbox
import ServiceManagement
import SwiftUI

let TEST = ProcessInfo.processInfo.environment["CANVAS_TEST"]   // "order" | "shot:<png>": see bottom

// ── the curtain ──────────────────────────────────────────────────────
final class CurtainView: NSView {
    // A click on the empty canvas must not pull the curtain over the window you are using.
    override func shouldDelayWindowOrdering(for event: NSEvent) -> Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { NSApp.preventWindowOrdering() }
}

@MainActor final class Curtain {
    private var panels: [CGDirectDisplayID: NSPanel] = [:]
    /// Curtain window number → its display.
    var numbers: [Int: CGDirectDisplayID] { Dictionary(panels.map { ($1.windowNumber, $0) }, uniquingKeysWith: { a, _ in a }) }

    /// Cover everything on this display.
    func cover(_ d: CGDirectDisplayID) { panel(d)?.orderFrontRegardless() }

    /// Cover everything on this display except what is at or above this window (any app's: window numbers are shared).
    func slide(_ d: CGDirectDisplayID, beneath window: Int) { panel(d)?.order(.below, relativeTo: window) }

    /// Leave this display uncovered.
    func lift(_ d: CGDirectDisplayID) { if let p = panels[d], p.isVisible { p.orderOut(nil) } }

    /// Forget displays that are gone.
    func keep(_ displays: [CGDirectDisplayID]) {
        for (d, p) in panels where !displays.contains(d) { p.close(); panels[d] = nil }
    }

    private func panel(_ d: CGDirectDisplayID) -> NSPanel? {
        guard let screen = NSScreen.screens.first(where: { $0.displayID == d }) else { return nil }
        if let p = panels[d] {
            if p.frame != screen.frame { p.setFrame(screen.frame, display: true) }
            return p
        }
        let p = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isReleasedWhenClosed = false
        p.level = .normal
        p.hidesOnDeactivate = false
        p.isFloatingPanel = false
        p.hasShadow = false
        p.animationBehavior = .none
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        p.backgroundColor = NSColor(srgbRed: 0.07, green: 0.07, blue: 0.09, alpha: 1)
        p.contentView = CurtainView()
        if TEST != nil { p.alphaValue = 0; p.ignoresMouseEvents = true }
        p.setFrame(screen.frame, display: true)
        panels[d] = p
        return p
    }

    func drop() { panels.values.forEach { $0.close() }; panels = [:] }
}

// ── displays ─────────────────────────────────────────────────────────
extension NSScreen {
    var displayID: CGDirectDisplayID { deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0 }
}

struct Display { let id: CGDirectDisplayID, bounds: CGRect, full: Bool }     // bounds as in the window list: y goes down

@MainActor func displays() -> [Display] {
    let full = fullScreenDisplays()
    return NSScreen.screens.map { s in
        let uuid = CGDisplayCreateUUIDFromDisplayID(s.displayID).map { CFUUIDCreateString(nil, $0.takeRetainedValue()) as String }
        // "Main" is the one entry there is when displays share their Spaces
        return Display(id: s.displayID, bounds: CGDisplayBounds(s.displayID), full: full.contains(uuid ?? "") || full.contains("Main"))
    }
}

/// UUIDs of the displays now showing a full-screen Space. No public call tells this about a display you are not on;
/// this one only reads, and needs no permission. If Apple removes it, no display counts as full screen.
private let readSpaces: (() -> [[String: Any]])? = {
    guard let lib = dlopen(nil, RTLD_NOW), let c = dlsym(lib, "CGSMainConnectionID"), let s = dlsym(lib, "CGSCopyManagedDisplaySpaces") else { return nil }
    let connection = unsafeBitCast(c, to: (@convention(c) () -> Int32).self)
    let copy = unsafeBitCast(s, to: (@convention(c) (Int32) -> Unmanaged<CFArray>?).self)
    return { copy(connection())?.takeRetainedValue() as? [[String: Any]] ?? [] }
}()

func fullScreenDisplays() -> Set<String> {
    Set((readSpaces?() ?? []).compactMap {
        ($0["Current Space"] as? [String: Any])?["type"] as? Int == 4 ? $0["Display Identifier"] as? String : nil
    })
}

// ── what is on screen, front to back ─────────────────────────────────
struct Seen {
    let number: Int, pid: pid_t, frame: CGRect, what: String
    var isWindow: Bool { frame.width > 120 && frame.height > 90 }       // strips like tab bars are not windows
}

func onScreen() -> [Seen] {
    (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []).compactMap {
        guard $0[kCGWindowLayer as String] as? Int == 0, let n = $0[kCGWindowNumber as String] as? Int,
              let pid = $0[kCGWindowOwnerPID as String] as? pid_t, let b = $0[kCGWindowBounds as String] as? NSDictionary,
              let f = CGRect(dictionaryRepresentation: b) else { return nil }
        return Seen(number: n, pid: pid, frame: f, what: $0[kCGWindowOwnerName as String] as? String ?? "?")
    }
}

/// On one display: which window the curtain belongs beneath, or nil to leave it. `list` is front to back, `mine` the curtain's numbers.
func settle(_ list: [Seen], mine: Set<Int>, front: pid_t, current: Int?) -> Int? {
    let above = list.prefix { !mine.contains($0.number) }
    // only the app you are in may change what is shown
    guard let top = above.first(where: { $0.pid == front && $0.isWindow }) else { return nil }
    // a dialog that lies inside the window you are in: keep both
    if let current, top.number != current, let cur = above.first(where: { $0.number == current }),
       cur.pid == top.pid, cur.frame.contains(top.frame), cur.frame != top.frame {
        return above.last?.number == current ? nil : current
    }
    return above.last?.number == top.number && above.count == 1 ? nil : top.number
}

enum Step: Equatable { case leave, lift, cover, beneath(Int) }
let nothing = 0         // "shown" on a display whose canvas is empty

/// What to do with the curtain of each display. `mine`: curtain number → display. `shown`: display → the window it
/// shows, or `nothing`; a display that is not in it is new, or comes back from full screen.
func plan(_ displays: [Display], _ list: [Seen], mine: [Int: CGDirectDisplayID], front: pid_t,
          shown: [CGDirectDisplayID: Int]) -> [CGDirectDisplayID: Step] {
    var on: [CGDirectDisplayID: [Seen]] = [:]
    for w in list {
        func overlap(_ d: Display) -> CGFloat { let r = d.bounds.intersection(w.frame); return r.isNull ? 0 : r.width * r.height }
        guard let d = mine[w.number] ?? displays.max(by: { overlap($0) < overlap($1) })?.id else { continue }
        on[d, default: []].append(w)
    }
    var steps: [CGDirectDisplayID: Step] = [:]
    for d in displays {
        let here = on[d.id] ?? []
        if d.full { steps[d.id] = .lift; continue }
        if let now = shown[d.id] {
            steps[d.id] = settle(here, mine: Set(mine.keys), front: front, current: now == nothing ? nil : now).map(Step.beneath) ?? .leave
        } else {
            let real = here.filter { mine[$0.number] == nil && $0.isWindow }
            steps[d.id] = (real.first { $0.pid == front } ?? real.first).map { .beneath($0.number) } ?? .cover
        }
    }
    return steps
}

// ── windows of other apps, through Accessibility ─────────────────────
struct OtherWindow { let app: NSRunningApplication; let element: AXUIElement; let title: String }

enum Windows {
    /// Terminal, iTerm2 and Safari are searched tab by tab in bin/canvas, so they are left out here.
    static let byTab: Set<String> = ["com.apple.Terminal", "com.googlecode.iterm2", "com.apple.Safari"]

    static func value(_ e: AXUIElement, _ key: String) -> AnyObject? {
        var v: AnyObject?
        return AXUIElementCopyAttributeValue(e, key as CFString, &v) == .success ? v : nil
    }

    static func list() -> [OtherWindow] {
        guard AXIsProcessTrusted() else { return [] }
        var out: [OtherWindow] = []
        for app in NSWorkspace.shared.runningApplications
        where app.activationPolicy == .regular && !byTab.contains(app.bundleIdentifier ?? "") {
            let e = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(e, 0.5)      // one stuck app must not hold up the rest
            for w in value(e, kAXWindowsAttribute) as? [AXUIElement] ?? [] {
                guard value(w, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole else { continue }
                out.append(.init(app: app, element: w, title: value(w, kAXTitleAttribute) as? String ?? ""))
            }
        }
        return out
    }

    static func raise(_ w: OtherWindow) {
        AXUIElementSetAttributeValue(w.element, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        AXUIElementPerformAction(w.element, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(w.element, kAXMainAttribute as CFString, kCFBooleanTrue)
    }
}

// ── bin/canvas serve ─────────────────────────────────────────────────
struct Hit: Decodable, Identifiable, Equatable {
    let key, kind, title, `where`, line: String
    var id: String { key }
}
struct Reply: Decodable {
    var n: Int?; var hits: [Hit]?; var ready: Int?; var part: Int?; var warn: [String]?; var shown: String?; var error: String?
}

@MainActor final class Engine {
    private let input = Pipe()
    private var buffer = Data()
    private let process = Process()
    var onReply: (Reply) -> Void = { _ in }

    func start(script: String) throws {
        let out = Pipe()
        process.executableURL = URL(fileURLWithPath: script)
        process.arguments = ["serve"]
        // An app's own PATH is minimal: give the script a python3 to find.
        process.environment = ProcessInfo.processInfo.environment.merging(["PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"]) { $1 }
        process.standardInput = input
        process.standardOutput = out
        process.terminationHandler = { _ in
            Task { @MainActor in self.onReply(Reply(error: "The search stopped. Quit Canvas and open it again.")) }
        }
        out.fileHandleForReading.readabilityHandler = { h in
            let d = h.availableData
            if d.isEmpty { h.readabilityHandler = nil; return }
            Task { @MainActor in self.feed(d) }
        }
        try process.run()
    }

    private func feed(_ d: Data) {
        buffer.append(d)
        while let nl = buffer.firstIndex(of: 10) {
            let line = buffer[buffer.startIndex..<nl]
            buffer = Data(buffer[buffer.index(after: nl)...])
            if let r = try? JSONDecoder().decode(Reply.self, from: Data(line)) { onReply(r) }
        }
    }

    func send(_ message: [String: Any]) {
        guard process.isRunning, var d = try? JSONSerialization.data(withJSONObject: message) else { return }
        d.append(10)
        try? input.fileHandleForWriting.write(contentsOf: d)
    }
}

// ── state ────────────────────────────────────────────────────────────
enum Row: Identifiable, Equatable {
    case hit(Hit), newTerminal, clear, putBack
    var id: String {
        switch self { case .hit(let h): h.key; case .newTerminal: "new"; case .clear: "clear"; case .putBack: "back" }
    }
}

@MainActor final class Model: ObservableObject {
    @Published var query = "" { didSet { if query != oldValue { selected = 0; ask() } } }
    @Published var hits: [Hit] = []
    @Published var selected = 0
    @Published var status = "Reading your windows…"
    @Published var focusTick = 0
    private(set) var curtainUp = false
    private var shown: [CGDirectDisplayID: Int] = [:]       // per display: the window it shows, or `nothing`
    private var before: [CGDirectDisplayID: Int] = [:]      // what a display showed until a search emptied it
    private var timer: Timer?

    let curtain = Curtain()
    let engine = Engine()
    var closePalette: () -> Void = {}
    private var others: [Int: OtherWindow] = [:]
    private var asked = 0

    var rows: [Row] {
        query.trimmingCharacters(in: .whitespaces).isEmpty
            ? [.newTerminal, .clear, .putBack] : hits.map(Row.hit)
    }

    func start() {
        // Canvas.app sits in <repo>/canvas, so the search is ../bin/canvas.
        let script = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("bin/canvas").path
        engine.onReply = { [weak self] in self?.got($0) }
        do { try engine.start(script: script) } catch { status = "Cannot start the search: \(script)" }
    }

    func reload() {
        let list = Windows.list()
        others = Dictionary(uniqueKeysWithValues: list.enumerated().map { ($0, $1) })
        engine.send(["reload": list.enumerated().map { ["id": $0, "app": $1.app.localizedName ?? "", "title": $1.title] }])
    }

    private func ask() {
        asked += 1
        engine.send(["q": query, "n": asked])
    }

    private func got(_ r: Reply) {
        if let n = r.n, n == asked, let h = r.hits {
            hits = h
            selected = min(selected, max(0, h.count - 1))
        }
        if let count = r.part { status = "\(count) so far, still reading terminals…"; ask() }
        if let count = r.ready {
            status = "\(count) tabs and windows"
            if let w = r.warn?.first { status += "  ·  " + w }
            else if !AXIsProcessTrusted() { status += "  ·  allow Accessibility to include other apps" }
            ask()
        }
        if let e = r.error { status = e }
        if let kind = r.shown {
            activate(kind: kind)
        }
    }

    private func lift(_ app: NSRunningApplication) {
        closePalette()
        NSApp.yieldActivation(to: app)
        app.activate(from: .current, options: [])
        // macOS may refuse; then do what a Dock click does. All its windows come up, and follow() keeps the front one.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            if !app.isActive, let url = app.bundleURL { NSWorkspace.shared.openApplication(at: url, configuration: .init()) }
            self.follow()
        }
    }

    private func activate(kind: String) {
        guard let bundle = ["T": "com.apple.Terminal", "I": "com.googlecode.iterm2", "S": "com.apple.Safari"][kind], let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first else { return }
        lift(app)
    }

    func run(_ row: Row) {
        switch row {
        case .clear: cover(); closePalette()
        case .putBack: putBack(); closePalette()
        case .newTerminal:
            makeRoom()
            engine.send(["new": true])
        case .hit(let h):
            makeRoom()
            if h.kind == "W" {
                guard let id = Int(h.key.split(separator: "|")[1]), let w = others[id], !w.app.isTerminated else {
                    status = "That window is no longer there."; return
                }
                Windows.raise(w)
                lift(w.app)
            } else { engine.send(["show": h.key]) }
        }
    }

    /// Empty canvas on every display that is not in full screen. The next window you go to is shown by itself.
    func cover() { empty(displays()); before = [:]; began() }

    /// The same, only on the display you are on, while the window you chose is on its way.
    private func makeRoom() {
        let here = NSScreen.main?.displayID
        let list = displays().filter { $0.id == here }
        for d in list where !d.full { if let w = shown[d.id], w != nothing { before[d.id] = w } }
        empty(list)
        began()
    }

    private func empty(_ list: [Display]) {
        for d in list where !d.full { curtain.cover(d.id); shown[d.id] = nothing }
    }

    func putBack() { curtain.drop(); curtainUp = false; shown = [:]; before = [:]; timer?.invalidate(); timer = nil }

    /// On each display only one window: the one you are in, or else the front one there.
    func only() {
        shown = [:]; before = [:]
        began()
        follow()
    }
    func toggle() { curtainUp ? putBack() : only() }

    private func began() {
        curtainUp = true
        guard timer == nil else { return }
        // Cmd-` and new windows send no notice to other apps, so look now and then. One look takes about a millisecond.
        let t = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.follow() } }
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func follow() {
        guard curtainUp, let front = NSWorkspace.shared.frontmostApplication?.processIdentifier,
              front != ProcessInfo.processInfo.processIdentifier else { return }
        let all = displays()
        curtain.keep(all.map(\.id))
        for (d, step) in plan(all, onScreen(), mine: curtain.numbers, front: front, shown: shown) {
            switch step {
            case .leave: break
            case .lift: curtain.lift(d); shown[d] = nil
            case .cover: curtain.cover(d); shown[d] = nothing
            case .beneath(let n):
                curtain.slide(d, beneath: n)
                shown[d] = n
                before[d] = nil
                // the window you searched for was on another display: give this one its own window back
                for (other, w) in before where shown[other] == nothing { curtain.slide(other, beneath: w); shown[other] = w }
                before = [:]
            }
        }
    }
}

// ── the search box ───────────────────────────────────────────────────
struct PaletteView: View {
    @ObservedObject var model: Model
    @FocusState private var typing: Bool
    @State private var showHelp = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("What do you want to see?", text: $model.query)
                    .textFieldStyle(.plain).font(.system(size: 22, weight: .light)).focused($typing)
                    .onSubmit { pick() }
                Button { showHelp.toggle() } label: { Image(systemName: "questionmark.circle") }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .popover(isPresented: $showHelp) { CanvasHelp() }
            }.padding(.horizontal, 18).padding(.vertical, 15)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(model.rows.enumerated()), id: \.element.id) { n, row in
                            RowView(row: row, selected: n == model.selected)
                                .onTapGesture { model.run(row) }
                        }
                        if model.rows.isEmpty { Text("Nothing matches").foregroundStyle(.secondary).padding(30) }
                    }.padding(8)
                }
                .onChange(of: model.selected) { _, n in if model.rows.indices.contains(n) { proxy.scrollTo(model.rows[n].id) } }
            }
            Divider()
            HStack {
                Text(model.status).lineLimit(1).truncationMode(.tail)
                Spacer()
                Text("⏎ show   esc close").fixedSize()
            }.font(.system(size: 11)).foregroundStyle(.secondary).padding(.horizontal, 16).padding(.vertical, 8)
        }
        .frame(width: 720, height: 460)
        .background(Color(red: 0.12, green: 0.12, blue: 0.15))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.12)))
        .preferredColorScheme(.dark)
        .onKeyPress(.downArrow) { move(1) }
        .onKeyPress(.upArrow) { move(-1) }
        .onKeyPress(.escape) { model.closePalette(); return .handled }
        .onChange(of: model.focusTick) { typing = true }
        .onReceive(NotificationCenter.default.publisher(for: .showAppHelp)) { _ in showHelp = true }
        .onAppear { if TEST == nil { typing = true } }
    }

    private func move(_ d: Int) -> KeyPress.Result {
        model.selected = max(0, min(model.rows.count - 1, model.selected + d)); return .handled
    }
    private func pick() {
        if model.rows.indices.contains(model.selected) { model.run(model.rows[model.selected]) }
    }
}

struct RowView: View {
    let row: Row
    let selected: Bool
    private var parts: (icon: String, title: String, sub: String, line: String) {
        switch row {
        case .newTerminal: ("plus.rectangle", "New terminal", "⌃⌥⌘N", "")
        case .clear: ("rectangle", "Empty canvas", "⌃⌥⌘⌫", "")
        case .putBack: ("rectangle.on.rectangle", "Show everything", "⌃⌥⌘0", "")
        case .hit(let h): (["T": "terminal", "I": "terminal", "S": "safari"][h.kind] ?? "macwindow", h.title, h.where, h.line)
        }
    }
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: parts.icon).frame(width: 20).foregroundStyle(.secondary).padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(parts.title).lineLimit(1)
                    Spacer()
                    Text(parts.sub).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                if !parts.line.isEmpty { Text(parts.line).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1) }
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Color.accentColor.opacity(0.35) : .clear))
        .contentShape(Rectangle())
    }
}

struct CanvasHelp: View {
    var body: some View {
        AppHelpView(appName: "Canvas", tagline: "An empty screen, and one window at a time.", usage: [
            ("macwindow", "Only the window you are in is visible. Go to another one as you always do, and it takes its place."),
            ("rectangle.on.rectangle", "⌃⌥⌘0: show everything, and back to one window."),
            ("magnifyingglass", "⌃⌥⌘Space: say what you want to see. It searches terminals, Claude sessions, Safari tabs and window titles."),
            ("rectangle", "⌃⌥⌘⌫: nothing at all."),
            ("plus.rectangle", "⌃⌥⌘N: a new terminal."),
        ], note: "Nothing is closed or moved: your windows wait behind the canvas. Notifications still appear unless a Focus is on.")
    }
}

final class PalettePanel: NSPanel {
    override var canBecomeKey: Bool { TEST == nil }     // a borderless window cannot by default
}

// ── app ──────────────────────────────────────────────────────────────
@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = Model()
    private var palette: PalettePanel!
    private var item: NSStatusItem!
    private var askedAccess = false

    func applicationDidFinishLaunching(_ n: Notification) {
        palette = PalettePanel(contentRect: NSRect(x: 0, y: 0, width: 720, height: 460), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        palette.isReleasedWhenClosed = false
        palette.level = .floating
        palette.isOpaque = false
        palette.backgroundColor = .clear
        palette.hidesOnDeactivate = false
        palette.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        palette.contentView = NSHostingView(rootView: PaletteView(model: model))
        model.closePalette = { [weak self] in self?.palette.orderOut(nil) }
        if let TEST { return runTest(TEST) }

        model.start()
        menuBar()
        hotkeys()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { if self.model.curtainUp { self.model.only() } }
        }
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { self.model.follow() }
            }
        }
        model.only()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { openPalette(); return false }

    @objc func openPalette() {
        if palette.isVisible { palette.orderOut(nil); return }
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        if let f = screen?.visibleFrame { palette.setFrameOrigin(NSPoint(x: f.midX - 360, y: f.midY - 130)) }
        model.query = ""
        model.selected = 0
        if !askedAccess {       // ask when it matters, not on top of an empty canvas
            askedAccess = true
            AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
        }
        NSApp.activate()
        palette.makeKeyAndOrderFront(nil)
        model.focusTick += 1
        model.reload()
    }
    @objc func empty() { model.run(.clear) }
    @objc func toggle() { model.toggle() }
    @objc func atLogin(_ i: NSMenuItem) {
        let me = SMAppService.mainApp
        do { if me.status == .enabled { try me.unregister() } else { try me.register() } } catch { NSSound.beep() }
        i.state = me.status == .enabled ? .on : .off
    }
    @objc func newTerminal() { model.run(.newTerminal) }
    @objc func help() {
        if !palette.isVisible { openPalette() }
        DispatchQueue.main.async { NotificationCenter.default.post(name: .showAppHelp, object: nil) }
    }

    private func menuBar() {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.dashed", accessibilityDescription: "Canvas")
        let m = NSMenu()
        for (title, action) in [("One window / everything   ⌃⌥⌘0", #selector(toggle)), ("Find a window…   ⌃⌥⌘Space", #selector(openPalette)), ("Empty canvas   ⌃⌥⌘⌫", #selector(empty)),
                                ("New terminal   ⌃⌥⌘N", #selector(newTerminal)),
                                ("Canvas Help", #selector(help))] {
            m.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        let login = m.addItem(withTitle: "Open at login", action: #selector(atLogin(_:)), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        m.addItem(.separator())
        m.addItem(withTitle: "Quit Canvas", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        item.menu = m
    }

    private func hotkeys() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, me in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let app = Unmanaged<AppDelegate>.fromOpaque(me!).takeUnretainedValue()
            let n = id.id
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    switch n { case 1: app.openPalette(); case 2: app.empty(); case 3: app.newTerminal(); default: app.toggle() }
                }
            }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), nil)
        for (n, key) in [(1, kVK_Space), (2, kVK_Delete), (3, kVK_ANSI_N), (4, kVK_ANSI_0)] {
            var ref: EventHotKeyRef?
            let s = RegisterEventHotKey(UInt32(key), UInt32(controlKey | optionKey | cmdKey), EventHotKeyID(signature: 0x434E5653, id: UInt32(n)), GetApplicationEventTarget(), 0, &ref)
            if s != noErr { model.status = "Shortcut \(n) is taken by another app (\(s))"; NSLog("Canvas: hotkey %d failed: %d", n, s) }
        }
    }

    // ── tests that leave the screen alone ────────────────────────────
    /// rules: the settle() decisions.   order: an INVISIBLE curtain beneath the front window, then what is above it.
    /// shot:<png>: draws the search box into a picture, off screen.
    private func runTest(_ what: String) {
        if what.hasPrefix("shot:") {
            model.query = "kron"
            model.hits = [Hit(key: "T|1|1", kind: "T", title: "kron", where: "Terminal · merlib-dump", line: "…the rotating machine and its tensor, in Kron's own words"),
                          Hit(key: "S|1|1", kind: "S", title: "Gabriel Kron - Wikipedia", where: "en.wikipedia.org", line: "Gabriel Kron was a Hungarian American electrical engineer"),
                          Hit(key: "W|1|1", kind: "W", title: "kron-notes.md", where: "Sublime Text", line: "")]
            model.status = "212 tabs and windows"
            palette.setFrameOrigin(NSPoint(x: -5000, y: -5000))
            palette.orderFrontRegardless()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [self] in
                let v = palette.contentView!
                let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
                v.cacheDisplay(in: v.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: String(what.dropFirst(5))))
                exit(0)
            }
            return
        }
        if what == "rules" {
            let big = CGRect(x: 0, y: 0, width: 800, height: 600), in1 = CGRect(x: 100, y: 100, width: 300, height: 200)
            func w(_ n: Int, _ pid: pid_t, _ f: CGRect? = nil) -> Seen { Seen(number: n, pid: pid, frame: f ?? big, what: "") }
            let c = w(99, 1)
            func s(_ l: [Seen], _ front: pid_t, _ cur: Int?) -> Int? { settle(l, mine: [99], front: front, current: cur) }
            precondition(s([w(1, 5), c, w(2, 5)], 5, 1) == nil)                     // settled: leave it
            precondition(s([c, w(1, 5)], 5, nil) == nil)                            // empty stays empty
            precondition(s([w(2, 5), w(1, 5), c], 5, 1) == 2)                       // Cmd-` to another window
            precondition(s([w(7, 6), w(8, 6), w(1, 5), c], 6, 1) == 7)              // Dock click lifts all: keep the front one
            precondition(s([w(3, 5, in1), w(1, 5), c], 5, 1) == nil)                // a dialog keeps its window
            precondition(s([w(3, 5, in1), w(1, 5), w(4, 5), c], 5, 1) == 1)         // ...and nothing else
            precondition(s([w(9, 7), w(1, 5), c], 5, 1) == 1 || s([w(9, 7), w(1, 5), c], 5, 1) == nil)  // another app pops up
            precondition(s([w(5, 5, CGRect(x: 0, y: 0, width: 800, height: 30)), c], 5, nil) == nil)    // a strip is no window

            // two displays: 1 the laptop (curtain 99), 2 the TV to its right (curtain 98). 5 = Terminal, 6 = SayTV, 7 = another app
            let tvFrame = CGRect(x: 1000, y: 0, width: 1920, height: 1080), lap = CGRect(x: 0, y: 0, width: 1000, height: 700)
            let c2 = w(98, 1, tvFrame)
            func p(_ l: [Seen], _ front: pid_t, _ shown: [CGDirectDisplayID: Int], tvFull: Bool = false) -> [CGDirectDisplayID: Step] {
                plan([Display(id: 1, bounds: lap, full: false), Display(id: 2, bounds: tvFrame, full: tvFull)], l, mine: [99: 1, 98: 2], front: front, shown: shown)
            }
            let term = w(10, 5), term2 = w(11, 5), tv = w(20, 6, tvFrame), film = w(21, 7, tvFrame)
            precondition(p([term, tv, film], 5, [:]) == [1: .beneath(10), 2: .beneath(20)])                     // both displays show one
            precondition(p([term, c, tv, c2, film], 5, [1: 10, 2: 20]) == [1: .leave, 2: .leave])               // in Terminal: the TV stays
            precondition(p([tv, c2, term, c], 6, [1: 10, 2: 20]) == [1: .leave, 2: .leave])                     // in SayTV: both stay
            precondition(p([term2, term, c, tv, c2], 5, [1: 10, 2: 20]) == [1: .beneath(11), 2: .leave])        // laptop changes alone
            precondition(p([tv, term, c], 6, [1: 10, 2: 20], tvFull: true) == [1: .leave, 2: .lift])            // full screen: no curtain
            precondition(p([tv, term, c], 5, [1: 10], tvFull: true) == [1: .leave, 2: .lift])
            precondition(p([tv, term, c, film], 5, [1: 10]) == [1: .leave, 2: .beneath(20)])                    // back from full screen
            precondition(p([term, c], 5, [1: 10]) == [1: .leave, 2: .cover])                                    // a display with no window
            precondition(p([c, term, tv, c2], 5, [1: nothing, 2: 20]) == [1: .leave, 2: .leave])                // empty stays empty
            print("rules: all pass"); exit(0)
        }
        let before = onScreen()
        model.only()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
            let now = onScreen(), mine = Set(model.curtain.numbers.keys)
            print("front app:", NSWorkspace.shared.frontmostApplication?.localizedName ?? "?", "· above the curtain:",
                  now.prefix { !mine.contains($0.number) }.map { "\($0.what) #\($0.number)" }, "· windows on screen:", before.count)
            model.putBack()
            exit(0)
        }
    }
}

@main enum Main {
    @MainActor static func main() {
        let app = NSApplication.shared, delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
