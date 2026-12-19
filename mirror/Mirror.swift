// Mirror.app — a piece of glass. A floating, borderless window that shows, live,
// exactly what is on the screen behind it (its own window excluded from capture).
// Keys: F = flip (true mirror), G = glass sheen on/off, Esc/⌘W = close, ⌘? = Help.
// Report card: mirror/mirror.feature
import AppKit
import SwiftUI
import ScreenCaptureKit
import CoreMedia
import VisionKit
import CoreImage

final class GlassWindow: NSWindow {
    override var canBecomeKey: Bool { true }   // borderless windows can't by default
    override var canBecomeMain: Bool { true }
}

final class GlassView: NSView {
    let image = CALayer()
    let sheen = CAGradientLayer()
    // Live Text: select text in what the glass sees (VisionKit, same engine as Preview/Photos).
    let textOverlay = ImageAnalysisOverlayView()
    let analyzer = ImageAnalyzer()
    let ciContext = CIContext()
    var latest: IOSurface?
    var frameDirty = false
    var analyzing = false
    var hovering = false
    var timer: Timer?
    var mirrored = false { didSet { layoutSublayers() } }
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer!.cornerRadius = 10
        layer!.masksToBounds = true
        layer!.borderWidth = 1
        layer!.borderColor = NSColor.white.withAlphaComponent(0.35).cgColor
        image.contentsGravity = .resize
        layer!.addSublayer(image)
        sheen.colors = [NSColor.white.withAlphaComponent(0.18).cgColor,
                        NSColor.white.withAlphaComponent(0.0).cgColor,
                        NSColor.white.withAlphaComponent(0.06).cgColor]
        sheen.startPoint = CGPoint(x: 0, y: 1); sheen.endPoint = CGPoint(x: 1, y: 0)
        layer!.addSublayer(sheen)
        textOverlay.preferredInteractionTypes = .textSelection
        textOverlay.autoresizingMask = [.width, .height]
        textOverlay.frame = bounds
        addSubview(textOverlay)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        // Re-read the text about once a second while the pointer is on the glass,
        // but never while a selection is held (it would be wiped).
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in self?.analyzeIfNeeded() }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() { super.layout(); layoutSublayers() }
    func layoutSublayers() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        image.frame = bounds; sheen.frame = bounds
        textOverlay.isHidden = mirrored   // mirrored text is unreadable; Live Text off while flipped
        image.setAffineTransform(mirrored ? CGAffineTransform(scaleX: -1, y: 1) : .identity)
        CATransaction.commit()
    }
    override func mouseEntered(with e: NSEvent) { hovering = true; frameDirty = true; analyzeIfNeeded() }
    override func mouseExited(with e: NSEvent) { hovering = false }

    func analyzeIfNeeded() {
        guard hovering, frameDirty, !analyzing, !mirrored, !textOverlay.hasActiveTextSelection,
              let surf = latest else { return }
        let ci = CIImage(ioSurface: surf)
        guard let cg = ciContext.createCGImage(ci, from: ci.extent) else { return }
        frameDirty = false; analyzing = true
        Task { @MainActor in
            defer { self.analyzing = false }
            let cfg = ImageAnalyzer.Configuration([.text])
            if let a = try? await analyzer.analyze(cg, orientation: .up, configuration: cfg),
               !textOverlay.hasActiveTextSelection {
                textOverlay.analysis = a
            }
        }
    }

    override func keyDown(with e: NSEvent) {
        if e.modifierFlags.contains(.command), e.charactersIgnoringModifiers == "c" {
            let t = textOverlay.selectedText
            if !t.isEmpty { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(t, forType: .string) }
            return
        }
        switch e.charactersIgnoringModifiers?.lowercased() {
        case "f": mirrored.toggle()
        case "g": sheen.isHidden.toggle()
        default:
            if e.keyCode == 53 { window?.close() } else { super.keyDown(with: e) }
        }
    }
    override var acceptsFirstResponder: Bool { true }
}

final class Capture: NSObject, SCStreamOutput, SCStreamDelegate {
    var stream: SCStream?
    weak var view: GlassView?
    weak var window: NSWindow?
    var display: SCDisplay?
    var displays: [SCDisplay] = []
    var filterApp: [SCRunningApplication] = []

    func start() async {
        // Ask macOS ONCE. If not allowed yet, never touch ScreenCaptureKit (each call re-prompts);
        // just open the right Settings pane and wait for the next launch.
        if !CGPreflightScreenCaptureAccess() {
            _ = CGRequestScreenCaptureAccess()
            await MainActor.run { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!) ; NSApp.terminate(nil) }
            return
        }
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            displays = content.displays
            filterApp = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
            await MainActor.run { self.restart() }
        } catch {
            await MainActor.run { self.showError("Screen Recording permission needed.\nSystem Settings ▸ Privacy & Security ▸ Screen Recording ▸ enable Mirror, then reopen.\n\n\(error.localizedDescription)") }
        }
    }

    @MainActor func showError(_ s: String) {
        // No second dialog on top of macOS's own prompt: just open the right Settings pane.
        print(s)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
    }

    /// Display under the window's centre, and the window's rect in that display's top-left points.
    @MainActor func geometry() -> (SCDisplay, CGRect, CGFloat)? {
        guard let w = window else { return nil }
        let f = w.frame
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        let centre = CGPoint(x: f.midX, y: primaryH - f.midY)
        guard let d = displays.first(where: { CGDisplayBounds($0.displayID).contains(centre) }) ?? displays.first else { return nil }
        let b = CGDisplayBounds(d.displayID)
        let r = CGRect(x: f.minX - b.minX, y: (primaryH - f.maxY) - b.minY, width: f.width, height: f.height)
        return (d, r, w.backingScaleFactor)
    }

    @MainActor func config(_ r: CGRect, _ s: CGFloat) -> SCStreamConfiguration {
        let c = SCStreamConfiguration()
        c.sourceRect = r
        c.width = max(2, Int(r.width * s)); c.height = max(2, Int(r.height * s))
        c.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        c.showsCursor = false
        c.queueDepth = 4
        return c
    }

    @MainActor func restart() {
        guard let (d, r, s) = geometry() else { return }
        let old = stream; stream = nil
        old?.stopCapture { _ in }
        display = d
        let filter = SCContentFilter(display: d, excludingApplications: filterApp, exceptingWindows: [])
        let st = SCStream(filter: filter, configuration: config(r, s), delegate: self)
        try? st.addStreamOutput(self, type: .screen, sampleHandlerQueue: .main)
        st.startCapture { err in if let err { print("capture:", err) } }
        stream = st
    }

    /// Window moved/resized: same display → cheap reconfigure; new display → restart.
    @MainActor func follow() {
        guard let (d, r, s) = geometry() else { return }
        if d.displayID != display?.displayID { restart(); return }
        stream?.updateConfiguration(config(r, s)) { _ in }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sb: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              let atts = CMSampleBufferGetSampleAttachmentsArray(sb, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let raw = atts.first?[.status] as? Int, SCFrameStatus(rawValue: raw) == .complete,
              let pb = CMSampleBufferGetImageBuffer(sb),
              let surf = CVPixelBufferGetIOSurface(pb)?.takeUnretainedValue() else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        view?.image.contents = surf
        view?.latest = surf; view?.frameDirty = true
        CATransaction.commit()
    }
    func stream(_ stream: SCStream, didStopWithError error: Error) { print("stopped:", error) }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: GlassWindow!
    let capture = Capture()
    var popover: NSPopover?

    func applicationDidFinishLaunching(_ n: Notification) {
        buildMenu()
        let vf = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        let rect = NSRect(x: vf.midX - 240, y: vf.midY - 160, width: 480, height: 320)
        window = GlassWindow(contentRect: rect, styleMask: [.borderless, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = .floating
        window.isMovableByWindowBackground = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.minSize = NSSize(width: 60, height: 40)
        let v = GlassView(frame: NSRect(origin: .zero, size: rect.size))
        v.autoresizingMask = [.width, .height]
        let menu = NSMenu()
        menu.addItem(withTitle: "Flip (Mirror)  F", action: #selector(flip), keyEquivalent: "")
        menu.addItem(withTitle: "Glass Sheen  G", action: #selector(sheen), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Mirror Help", action: #selector(help), keyEquivalent: "")
        menu.addItem(withTitle: "Quit Mirror", action: #selector(NSApp.terminate(_:)), keyEquivalent: "")
        v.menu = menu
        window.contentView = v
        window.delegate = self
        capture.view = v; capture.window = window
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(v)
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.addObserver(forName: .showAppHelp, object: nil, queue: .main) { [weak self] _ in self?.help() }
        Task { await capture.start() }
    }

    func windowDidMove(_ n: Notification) { capture.follow() }
    func windowDidResize(_ n: Notification) { capture.follow() }
    func windowDidChangeScreen(_ n: Notification) { capture.restart() }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }

    @objc func flip() { (window.contentView as? GlassView)?.mirrored.toggle() }
    @objc func sheen() { (window.contentView as? GlassView)?.sheen.isHidden.toggle() }
    @objc func help() {
        let p = NSPopover()
        p.behavior = .transient
        p.contentViewController = NSHostingController(rootView: AppHelpView(
            appName: "Mirror",
            tagline: "A piece of glass. It shows, live, what is on the screen behind it.",
            usage: [("hand.draw", "Drag anywhere to move; drag an edge to resize"),
                    ("arrow.left.and.right.righttriangle.left.righttriangle.right", "F flips it into a true mirror"),
                    ("sparkles", "G toggles the glass sheen"),
                    ("contextualmenu.and.cursorarrow", "Right-click for the menu"),
                    ("text.cursor", "Hover, then drag over any text to select it; ⌘C copies"),
                    ("escape", "Esc closes")],
            note: "Needs Screen Recording permission the first time.").frame(width: 320))
        guard let v = window.contentView else { return }
        p.show(relativeTo: v.bounds, of: v, preferredEdge: .maxY)
        popover = p
    }

    func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Mirror", action: #selector(NSApp.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        let winItem = NSMenuItem(); main.addItem(winItem)
        let winMenu = NSMenu(title: "Window")
        winMenu.addItem(withTitle: "Flip (Mirror)", action: #selector(flip), keyEquivalent: "f")
        winMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        winItem.submenu = winMenu
        let helpItem = NSMenuItem(); main.addItem(helpItem)
        let helpMenu = NSMenu(title: "Help")
        helpMenu.addItem(withTitle: "Mirror Help", action: #selector(help), keyEquivalent: "?")
        helpItem.submenu = helpMenu
        NSApp.mainMenu = main
        NSApp.helpMenu = helpMenu
    }
}

@main
struct Main {
    static func main() {
        let app = NSApplication.shared
        let d = AppDelegate()
        app.delegate = d
        app.setActivationPolicy(.regular)
        app.run()
    }
}
