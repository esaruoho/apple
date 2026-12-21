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
import Vision
import AVKit
import WebKit

final class GlassWindow: NSWindow {
    override var canBecomeKey: Bool { true }   // borderless windows can't by default
    override var canBecomeMain: Bool { true }
}

/// Thin strip along the top edge: the only place a drag moves the glass.
final class GripView: NSView {
    override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true
        layer!.backgroundColor = NSColor.white.withAlphaComponent(0.12).cgColor }
    required init?(coder: NSCoder) { fatalError() }
    override var mouseDownCanMoveWindow: Bool { true }
    override func mouseDown(with e: NSEvent) { window?.performDrag(with: e) }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
}

/// Real text behind a terminal window, used to replace the OCR guess on copy.
/// The lens (bin/lens) is the ONE text reader and record store. Mirror asks it; it does not read apps itself.
enum Lens {
    static let script = (NSString(string: "~/work/apple/bin/lens").expandingTildeInPath)
    /// Runs `bin/lens <args>`, optionally feeding stdin. Returns stdout, or nil on failure.
    @discardableResult
    static func run(_ args: [String], stdin: String? = nil) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: script)
        p.arguments = args
        let out = Pipe(), inp = Pipe()
        p.standardOutput = out
        if stdin != nil { p.standardInput = inp }
        do { try p.run() } catch { return nil }
        if let s = stdin, let d = s.data(using: .utf8) {
            inp.fileHandleForWriting.write(d); try? inp.fileHandleForWriting.close()
        }
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { return nil }
        return String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
    }
}

enum TerminalText {
    /// Every visible line of the terminal window, from lens (Terminal: by window id; iTerm2: all sessions).
    static func lines(owner: String, windowID: CGWindowID) -> [[String]] {
        guard let json = Lens.run(["terminal-lines", "--owner", owner, "--window-id", "\(windowID)"]),
              let data = json.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String]] else { return [] }
        return arr
    }
    static func score(_ a: String, _ b: String) -> Double {   // share of equal chars, position-aligned
        let x = Array(a), y = Array(b)
        guard !x.isEmpty, x.count <= y.count else { return 0 }
        var best = 0
        for off in 0...(y.count - x.count) {
            var n = 0
            for i in 0..<x.count where x[i] == y[off + i] { n += 1 }
            best = max(best, n)
        }
        return Double(best) / Double(x.count)
    }
    /// Best substring of `line` matching `frag` (same length), or nil.
    static func align(_ frag: String, in line: String) -> String? {
        let x = Array(frag), y = Array(line)
        guard !x.isEmpty, x.count <= y.count else { return x.count > y.count ? line : nil }
        var best = (0, 0)
        for off in 0...(y.count - x.count) {
            var n = 0
            for i in 0..<x.count where x[i] == y[off + i] { n += 1 }
            if n > best.0 { best = (n, off) }
        }
        return String(y[best.1..<(best.1 + x.count)])
    }
    static func exact(for ocr: String, owner: String, windowID: CGWindowID) -> String? {
        let sources = lines(owner: owner, windowID: windowID)
        guard !sources.isEmpty else { return nil }
        let want = ocr.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !want.isEmpty else { return nil }
        var bestOut: [String] = []; var bestScore = 0.0
        for src in sources {
            var out: [String] = []; var total = 0.0; var from = 0
            for w in want {
                var pick = (0.0, -1)
                for j in from..<src.count {
                    let s = score(w, src[j]); if s > pick.0 { pick = (s, j) }
                }
                if pick.1 >= 0, pick.0 >= 0.6, let a = align(w, in: src[pick.1]) {
                    out.append(a); total += pick.0; from = pick.1 + 1
                } else { out.append(w) }
            }
            if total > bestScore { bestScore = total; bestOut = out }
        }
        return bestScore > 0 ? bestOut.joined(separator: "\n") : nil
    }
}

final class GlassView: NSView, ImageAnalysisOverlayViewDelegate {
    let image = CALayer()
    let sheen = CAGradientLayer()
    // Live Text, ONE overlay per window under the glass, so side-by-side windows are never
    // read as one picture (that merged lines across terminals). ⌘C swaps the OCR guess for the
    // terminal's real text when the window is Terminal or iTerm2 (TerminalText).
    struct Region { let rect: CGRect; let windowID: CGWindowID; let owner: String }
    var overlays: [(ImageAnalysisOverlayView, Region)] = []
    let analyzer = ImageAnalyzer()
    let ciContext = CIContext()
    let grip = GripView()
    /// Pinned highlights: every finished selection stays painted on the snapshot (until Space
    /// re-snaps), so a new click-drag never makes the earlier ones disappear.
    let pins = CALayer()
    var lineBoxes: [CGRect] = []        // text lines of the snapshot, view coords (Vision)
    var dragStart: CGPoint?
    var latest: IOSurface?
    var analyzing = false
    var hovering = false
    /// While the pointer is on the glass the picture holds still: a frozen facsimile, so the
    /// selectable text sits exactly on the text you see. Leave (or press Space) to refresh.
    /// Frozen = a still snapshot on the glass. The screen stream is STOPPED while frozen (no 60 fps for nothing)
    /// and restarted the moment the glass goes live again.
    var frozen = false { didSet { if frozen != oldValue { onFrozen?(frozen) } } }
    var onFrozen: ((Bool) -> Void)?
    var snapOnNextFrame = false     // Space-unfreeze: take the fresh snapshot from the first new live frame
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
        layer!.addSublayer(pins)
        addSubview(grip)
        addSubview(stage.view)
        addSubview(stage.bar)
        addSubview(stage.replyPanel)
        // Mouse-up after a drag on the glass = a finished selection → remember it.
        NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] e in
            if let self, e.window === self.window { self.dragStart = self.convert(e.locationInWindow, from: nil) }
            return e
        }
        NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] e in
            if let self, e.window === self.window, let a = self.dragStart {
                let b = self.convert(e.locationInWindow, from: nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    if self.anySelection { self.pin(from: a, to: b) }
                }
            }
            return e
        }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { fatalError() }
    // Dragging the glass selects text; only the grip bar (top edge) moves the window.
    override var mouseDownCanMoveWindow: Bool { false }
    override func layout() { super.layout(); layoutSublayers() }
    func layoutSublayers() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        image.frame = bounds; sheen.frame = bounds
        pins.frame = bounds; pins.isHidden = mirrored
        grip.frame = NSRect(x: 0, y: bounds.height - 14, width: bounds.width, height: 14)
        stage.layout(in: bounds)
        for (o, _) in overlays { o.isHidden = mirrored }
        image.setAffineTransform(mirrored ? CGAffineTransform(scaleX: -1, y: 1) : .identity)
        CATransaction.commit()
    }
    // Re-entering a glass that is already frozen must NOT re-snap: that rebuilds the text
    // overlays and kills anything they own (share sheet, Look Up, context menu).
    override func mouseEntered(with e: NSEvent) { hovering = true; if !frozen { freezeAndRead() } }
    override func mouseExited(with e: NSEvent) {
        hovering = false
        if !anySelection { frozen = false; clearOverlays() }
    }
    /// ⌘C with nothing selected: the picture to the clipboard — the playing video frame if a film is up,
    /// else what is under the glass (the frozen snapshot, or the live frame).
    func copyPicture() {
        func put(_ cg: CGImage) {
            let img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
            NSPasteboard.general.clearContents(); NSPasteboard.general.writeObjects([img]); flash()
        }
        if !stage.view.isHidden, let p = stage.player.player, let asset = p.currentItem?.asset {
            let g = AVAssetImageGenerator(asset: asset)
            g.appliesPreferredTrackTransform = true
            g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
            let t = p.currentTime()
            g.generateCGImageAsynchronously(for: t) { cg, _, _ in
                if let cg { DispatchQueue.main.async { put(cg) } }
            }
            return
        }
        guard let surf = latest else { return }
        let ci = CIImage(ioSurface: surf)
        if let cg = CIContext().createCGImage(ci, from: ci.extent) { put(cg) }
    }
    func clearPins() { pins.sublayers?.forEach { $0.removeFromSuperlayer() } }
    func clearOverlays() { for (o, _) in overlays { o.removeFromSuperview() }; overlays = [] }
    /// Live frame from the stream; ignored while frozen.
    func show(_ surf: IOSurface) {
        latest = surf
        guard !frozen else { return }
        if snapOnNextFrame { snapOnNextFrame = false; freezeAndRead(); return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        image.contents = surf
        CATransaction.commit()
    }
    /// Snapshot the current frame (copied, the stream reuses its surfaces), show it, read its text.
    func freezeAndRead() {
        guard !mirrored, let surf = latest else { return }
        let ci = CIImage(ioSurface: surf)
        guard let full = ciContext.createCGImage(ci, from: ci.extent) else { return }
        frozen = true
        clearOverlays(); clearPins(); lineBoxes = []; lastSaved = ""
        CATransaction.begin(); CATransaction.setDisableActions(true)
        image.contents = full
        CATransaction.commit()
        read(full)
    }
    var anySelection: Bool { overlays.contains { $0.0.hasActiveTextSelection } }

    /// Visible part of each on-screen window beneath the glass, in view coordinates, front to back.
    func regions() -> [Region] {
        guard let w = window else { return [] }
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        let gf = w.frame
        let glass = CGRect(x: gf.minX, y: primaryH - gf.maxY, width: gf.width, height: gf.height) // top-left global
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenBelowWindow, .excludeDesktopElements],
                                                    CGWindowID(w.windowNumber)) as? [[String: Any]] else { return [] }
        var taken: [CGRect] = []
        var out: [Region] = []
        for info in list {
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let bd = info[kCGWindowBounds as String] as? NSDictionary,
                  let b = CGRect(dictionaryRepresentation: bd) else { continue }
            var r = b.intersection(glass)
            if r.isNull || r.width < 20 || r.height < 12 { continue }
            for t in taken { r = Self.subtract(r, t) }   // cut away the parts covered by windows in front
            if r.isNull || r.width < 20 || r.height < 12 { continue }
            taken.append(b)
            // to view coords (bottom-left origin)
            let v = CGRect(x: r.minX - glass.minX, y: glass.maxY - r.maxY, width: r.width, height: r.height)
            out.append(Region(rect: v, windowID: info[kCGWindowNumber as String] as? CGWindowID ?? 0,
                              owner: info[kCGWindowOwnerName as String] as? String ?? ""))
        }
        return out
    }
    /// Largest rectangle of `r` left after removing `cut`.
    static func subtract(_ r: CGRect, _ cut: CGRect) -> CGRect {
        let i = r.intersection(cut)
        if i.isNull { return r }
        let parts = [CGRect(x: r.minX, y: r.minY, width: i.minX - r.minX, height: r.height),
                     CGRect(x: i.maxX, y: r.minY, width: r.maxX - i.maxX, height: r.height),
                     CGRect(x: r.minX, y: r.minY, width: r.width, height: i.minY - r.minY),
                     CGRect(x: r.minX, y: i.maxY, width: r.width, height: r.maxY - i.maxY)]
        return parts.filter { $0.width > 0 && $0.height > 0 }.max { $0.width * $0.height < $1.width * $1.height } ?? .null
    }

    func read(_ full: CGImage) {
        guard bounds.width > 0 else { return }
        let scale = CGFloat(full.width) / bounds.width
        let regs = regions()
        analyzing = true
        Task { @MainActor in
            defer { self.analyzing = false }
            var results: [(ImageAnalysis, Region)] = []
            for r in regs {
                // CGImage is top-left; view rect is bottom-left.
                let px = CGRect(x: r.rect.minX * scale, y: (bounds.height - r.rect.maxY) * scale,
                                width: r.rect.width * scale, height: r.rect.height * scale).integral
                guard let crop = full.cropping(to: px),
                      let a = try? await analyzer.analyze(crop, orientation: .up, configuration: .init([.text]))
                else { continue }
                results.append((a, r))
                lineBoxes += Self.lines(in: crop, region: r.rect)
            }
            guard frozen else { return }
            clearOverlays()
            overlays = results.map { a, r in
                let o = ImageAnalysisOverlayView(frame: r.rect)
                o.preferredInteractionTypes = .textSelection
                o.analysis = a
                o.delegate = self          // adds "Ask Claude" to the right-click menu
                addSubview(o, positioned: .below, relativeTo: stage.view)
                return (o, r)
            }
        }
    }

    /// Text-line rectangles in a crop, mapped into view coordinates.
    static func lines(in img: CGImage, region: CGRect) -> [CGRect] {
        let req = VNRecognizeTextRequest(); req.recognitionLevel = .fast; req.usesLanguageCorrection = false
        try? VNImageRequestHandler(cgImage: img).perform([req])
        return (req.results ?? []).map { o in
            let b = o.boundingBox   // normalized, bottom-left: same orientation as the view
            return CGRect(x: region.minX + b.minX * region.width, y: region.minY + b.minY * region.height,
                          width: b.width * region.width, height: b.height * region.height)
        }
    }
    /// Paint the drag from a to b as a lasting highlight, following the text lines like a selection.
    func pin(from a: CGPoint, to b: CGPoint) {
        let (top, bot) = a.y >= b.y ? (a, b) : (b, a)      // view coords: larger y = higher
        let hit = lineBoxes.filter { $0.maxY >= bot.y && $0.minY <= top.y }
                           .sorted { $0.midY > $1.midY }
        var rects: [CGRect] = []
        for (i, l) in hit.enumerated() {
            var x0 = l.minX, x1 = l.maxX
            let first = i == 0, last = i == hit.count - 1
            if first && last { x0 = max(l.minX, min(a.x, b.x)); x1 = min(l.maxX, max(a.x, b.x)) }
            else if first { x0 = max(l.minX, top.x) }
            else if last { x1 = min(l.maxX, bot.x) }
            if x1 - x0 > 2 { rects.append(CGRect(x: x0, y: l.minY - 1, width: x1 - x0, height: l.height + 2)) }
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for r in rects {
            let h = CALayer(); h.frame = r; h.cornerRadius = 3
            h.backgroundColor = NSColor.systemYellow.withAlphaComponent(0.35).cgColor
            pins.addSublayer(h)
        }
        CATransaction.commit()
        rememberSelection()
    }

    /// Every finished selection is remembered: clipboard + appended to the clip log.
    static let logURL: URL = {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Mirror", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d.appendingPathComponent("clips.md")
    }()
    var lastSaved = ""
    // ── Right-click a selection → Ask Claude ──
    func overlayView(_ overlayView: ImageAnalysisOverlayView, updatedMenuFor menu: NSMenu, for event: NSEvent, at point: CGPoint) -> NSMenu {
        guard overlays.contains(where: { $0.0.hasActiveTextSelection }) else { return menu }
        let ask = NSMenuItem(title: "Ask Claude about this", action: #selector(askClaudeNow), keyEquivalent: "")
        let askQ = NSMenuItem(title: "Ask Claude a question about this…", action: #selector(askClaudeQuestion), keyEquivalent: "")
        let hue = NSMenuItem(title: "Hue this — when, who, thread, video", action: #selector(hueSelection), keyEquivalent: "")
        ask.target = self; askQ.target = self; hue.target = self
        menu.insertItem(.separator(), at: 0); menu.insertItem(hue, at: 0); menu.insertItem(askQ, at: 0); menu.insertItem(ask, at: 0)
        return menu
    }
    @objc func askClaudeNow() {
        guard let t = copySelection() else { return }
        stage.askAgent(selection: t, question: "")
    }
    /// Hue: the selected lines stay word for word; under each, the facts we hold (bin/hue, zero token).
    @objc func hueSelection() {
        guard let t = copySelection() else { return }
        stage.hue(t, facets: nil)
    }
    @objc func askClaudeQuestion() {
        guard let t = copySelection() else { return }
        stage.agentSelection = t
        stage.bar.isHidden = false
        stage.setPlaceholder("Your question to Claude about the selection — Enter sends")
        window?.makeFirstResponder(stage.ask)
    }
    func rememberSelection() {
        guard let t = copySelection(), t != lastSaved else { return }
        lastSaved = t
        let owners = overlays.filter { $0.0.hasActiveTextSelection }.map { $0.1.owner }.joined(separator: ", ")
        // lens stores the record AND appends the clips.md view entry AND writes the vault note.
        Lens.run(["record", "--app", owners.components(separatedBy: ", ").first ?? "?",
                  "--owners", owners, "--stdin"], stdin: t)
        flash()
    }
    /// Brief border pulse = "saved".
    func flash() {
        let a = CABasicAnimation(keyPath: "borderColor")
        a.fromValue = NSColor.systemGreen.cgColor; a.toValue = layer!.borderColor
        a.duration = 0.6
        layer!.add(a, forKey: "saved")
    }

    @discardableResult
    func copySelection() -> String? {
        var parts: [String] = []
        for (o, r) in overlays where o.hasActiveTextSelection {
            let ocr = o.selectedText
            parts.append(TerminalText.exact(for: ocr, owner: r.owner, windowID: r.windowID) ?? ocr)
        }
        let t = parts.joined(separator: "\n")
        if t.isEmpty { return nil }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(t, forType: .string)
        return t
    }

    let stage = StageLayer()
    /// ⌘C (key or Edit menu): text highlighted in the answer panel wins; then a glass selection; else a photo.
    @objc func copy(_ sender: Any?) {
        let glassCopy = { [weak self] in guard let self else { return }; if self.copySelection() == nil { self.copyPicture() } }
        guard !stage.replyPanel.isHidden else { glassCopy(); return }
        stage.replyWeb.evaluateJavaScript("window.getSelection().toString()") { r, _ in
            if let t = r as? String, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                NSPasteboard.general.clearContents(); NSPasteboard.general.setString(t, forType: .string)
                self.stage.mic.stringValue = "Copied."; self.stage.setPlaceholder("Copied.")
            } else { glassCopy() }
        }
    }
    override func keyDown(with e: NSEvent) {
        if e.modifierFlags.contains(.command), e.charactersIgnoringModifiers == "c" { copy(nil); return }
        if e.modifierFlags.contains(.command), e.charactersIgnoringModifiers == "f" {   // search the transcript
            window?.makeFirstResponder(stage.sideText)
            let it = NSMenuItem(); it.tag = Int(NSTextFinder.Action.showFindInterface.rawValue)
            stage.sideText.performTextFinderAction(it); return
        }
        // The talk-show keys work right here on the glass (bin/host must be running).
        // ⌥← / ⌥→ = the clip just before / after this one in the same film.
        if e.keyCode == 123 && e.modifierFlags.contains(.option) { stage.call("/context?d=-1"); return }
        if e.keyCode == 124 && e.modifierFlags.contains(.option) { stage.call("/context?d=1"); return }
        if e.keyCode == 123 && e.modifierFlags.contains(.shift) { stage.prevAnswer(); return }
        if e.keyCode == 124 && e.modifierFlags.contains(.shift) { stage.nextAnswer(); return }
        if e.keyCode == 123 { stage.seek(-5); return }
        if e.keyCode == 124 { stage.seek(5); return }
        // Tools are on ⌥ so plain typing is free for questions.
        if e.modifierFlags.contains(.option) {
            switch e.charactersIgnoringModifiers?.lowercased() {
            case "f": mirrored.toggle()
            case "g": sheen.isHidden.toggle()
            case "r": freezeAndRead()              // re-snapshot what is under the glass now
            case "k": stage.togglePlay()
            case "v": stage.view.isHidden.toggle()
            case "x": stage.call("/cull?film=1")
            case "b": stage.toggleDock()
            case "v": stage.toggleViewer()
            case "e": if stage.viewerMode { stage.toggleViewer() }; stage.toggleEditor()
            case "l": _ = stage.resumePlace()
            case "r": stage.replyPanel.isHidden = false; stage.replyPanel.superview?.addSubview(stage.replyPanel)
            case "n": stage.call("/agent-new"); stage.replyPanel.isHidden = true
            case "p": stage.previewSelection()
            case "s": if !stage.keepSelectionAsAnswer() { stage.reelSentence() }          // keep this sentence as a Reel
            case "i": stage.markIn()                // reel from here…
            case "o": stage.markOut()               // …to here
            case "w": stage.call("/film")             // whole film: every part in order, plays straight through
            case "c": stage.continuous.toggle(); stage.player.player?.actionAtItemEnd = stage.continuous ? .advance : .pause; stage.mic.stringValue = stage.continuous ? "Carry on into the next part: ON" : "Carry on: OFF — stays on this clip"
            default: break
            }
            return
        }
        // Enter / keypad Enter on the glass = Enter in the ask box: send what you SAID (or typed),
        // so you never have to click into the field first.
        if e.keyCode == 36 || e.keyCode == 76 {
            if stage.ask.stringValue.trimmingCharacters(in: .whitespaces).isEmpty {
                stage.bar.isHidden = false; stage.fadeOutForAsk(); stage.expectAnswer = true; stage.call("/answer")
            } else { stage.submit() }
            return
        }
        if e.keyCode == 53, !stage.replyPanel.isHidden { stage.replyPanel.isHidden = true; return }
        if e.keyCode == 53 { if !stage.view.isHidden || !stage.bar.isHidden { stage.closeVideo() } else { window?.close() }; return }
        // Space: TAP = ask (what you said + highlighted). HOLD while it plays = extract: the words
        // spoken while Space is down become a Reel when you let go.
        if e.charactersIgnoringModifiers == " " {
            if !e.isARepeat { spaceDown = Date(); stage.holdStart() }
            return
        }
        // A selection in the transcript: [ ] move its start a word, { } move its end a word.
        if stage.sideText.selectedRange().length > 0, let c = e.characters, ["[", "]", "{", "}"].contains(c) {
            switch c { case "[": stage.trimSelection(start: -1, end: 0)
                       case "]": stage.trimSelection(start: 1, end: 0)
                       case "{": stage.trimSelection(start: 0, end: -1)
                       default:  stage.trimSelection(start: 0, end: 1) }
            return
        }
        // Any other typed character starts a question in the ask box.
        if let c = e.characters, !c.isEmpty, !e.modifierFlags.contains(.command),
           c.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) {
            stage.startTyping(c, in: window)
            return
        }
        super.keyDown(with: e)
    }
    var spaceDown: Date?
    override func keyUp(with e: NSEvent) {
        guard e.charactersIgnoringModifiers == " ", let d = spaceDown else { super.keyUp(with: e); return }
        spaceDown = nil
        if stage.view.isHidden {        // the MIRROR: a tap of Space = unfreeze, clear highlights, fresh live picture
            stage.holdCancel(); frozen = false; clearPins(); clearOverlays(); snapOnNextFrame = true; return
        }
        if Date().timeIntervalSince(d) < 0.35 { stage.holdCancel(); stage.call("/answer") }   // a tap asks (video up)
        else { stage.holdEnd() }                                                              // a hold extracts
    }
    /// Scratch: two-finger sideways swipe / scroll wheel scrubs the video.
    override func scrollWheel(with e: NSEvent) {
        let dx = abs(e.scrollingDeltaX) > abs(e.scrollingDeltaY) ? e.scrollingDeltaX : -e.scrollingDeltaY
        if stage.view.isHidden || dx == 0 { super.scrollWheel(with: e); return }
        stage.scratch(Double(dx) * (e.hasPreciseScrollingDeltas ? 0.05 : 0.5))
    }
    override var acceptsFirstResponder: Bool { true }
}

/// The video layer on the glass: follows bin/host's stage (127.0.0.1:8790) and plays its answer
/// right here, so highlighting + asking never takes you off the mirror.
final class StageLayer {
    /// Frosted glass panel for the answer: video on top, the sentence being spoken below.
    let view = NSVisualEffectView()
    let player = AVPlayerView()
    let caption = NSTextField(wrappingLabelWithString: "")   // sidebar header: who · answer n/N · status
    /// Right sidebar, full height of the glass: the whole transcript of the playing part, spoken word lit.
    let side = NSVisualEffectView()
    /// The agent's reply to what you selected on the glass.
    let replyPanel = NSVisualEffectView()
    lazy var replyWeb: WKWebView = {
        let w = WKWebView(frame: .zero); w.setValue(false, forKey: "drawsBackground")
        w.navigationDelegate = replyNav; return w
    }()
    lazy var replyNav = ReplyNav(stage: self)
    var replyLoaded = false, pendingReply: [String: Any]?
    var replyT = 0.0
    var lastReply: [[String: Any]] = []
    var replySize = NSSize(width: max(320, UserDefaults.standard.double(forKey: "replyW")),
                           height: max(200, UserDefaults.standard.double(forKey: "replyH")))
    lazy var replyGrip: ReplyGrip = ReplyGrip(stage: self)
    /// The panel hangs from the bottom-right; the grip at its top-left corner drags it bigger or smaller.
    func layoutReply(in b: NSRect) {
        if UserDefaults.standard.double(forKey: "replyW") == 0 { replySize = NSSize(width: 640, height: 560) }
        let w = min(max(320, replySize.width), b.width - 40), h = min(max(200, replySize.height), b.height - 90)
        replyPanel.frame = NSRect(x: b.width - w - 20, y: 70, width: w, height: h)
        replyWeb.frame = replyPanel.bounds.insetBy(dx: 2, dy: 2)
        replyGrip.frame = NSRect(x: 0, y: h - 18, width: 18, height: 18)
        replyPanel.addSubview(replyGrip)
    }
    // ── Hue: the selected lines word for word, the facts we hold bolted under each (bin/hue, zero token).
    var hueSel = "", hueMd = ""
    func hue(_ t: String, facets: String?) {
        hueSel = t
        mic.stringValue = "Hueing your selection… (searching the whole archive, ~10 s)"; setPlaceholder(mic.stringValue)
        DispatchQueue.global().async { [weak self] in
            let p = Process(), inp = Pipe(), out = Pipe()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            p.arguments = [NSHomeDirectory() + "/work/apple/bin/hue", "--md"] + (facets.map { ["--facets", $0] } ?? [])
            p.standardInput = inp; p.standardOutput = out; p.standardError = out
            var md = ""
            do {
                try p.run()
                inp.fileHandleForWriting.write(t.data(using: .utf8)!); try? inp.fileHandleForWriting.close()
                md = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                p.waitUntilExit()
            } catch { md = "hue could not run: \(error.localizedDescription)" }
            if !md.contains("\u{21B3}") { md += "\n\n*No source found: these lines are not quoted anywhere in merlib-dump, convey-packs or the film transcripts.*" }
            let first = t.split(separator: "\n").first.map(String.init) ?? t
            DispatchQueue.main.async {
                guard let self else { return }
                self.hueMd = md
                let log = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("Mirror/hue.log")
                try? ("\(Date())\nFACETS: \(facets ?? "default")\nSELECTION:\n\(t)\nHUE:\n\(md)\n\n").write(to: log, atomically: true, encoding: .utf8)
                self.mic.stringValue = "Hued. Pick an offer, or ask about these lines."; self.setPlaceholder(self.mic.stringValue)
                if self.viewerMode { self.toggleViewer() }
                self.replyPanel.superview?.addSubview(self.replyPanel)   // above the frozen-glass overlays, like ⌥R
                self.showReply(["t": Date().timeIntervalSince1970, "hist": [
                    ["who": "you", "text": "Hue" + (facets.map { " (\($0))" } ?? "") + ": " + first],
                    ["who": "hue", "text": md]]])
            }
        }
    }
    /// The marked lines + what Hue found, handed to Claude with a question. Original lines stay word for word.
    func hueAsk(_ kind: String) {
        let presets = [
            "devices": "List every device, board, chip and part named in these lines and their sources: who used it, when, and what for.",
            "timeline": "Make a dated timeline from these lines and their sources: who said or posted what, when, and what they shared (video, attachments, code, measurements).",
            "principles": "Connect these lines to the archive's principles and frameworks (ledgers, whiteboards, the open-system synthesis). Keep every original fact; add the connections and cite them."]
        let facts = hueMd.components(separatedBy: "\n").filter { !$0.hasPrefix("**Offer:**") && !$0.hasPrefix("**Ask Claude") }.joined(separator: "\n")
        let grounded = hueSel + "\n\n--- What Hue already found for these lines (zero-token lookup; use it, cite it) ---\n" + facts
            + "\n\nKeep the selected lines word for word and bolt your answer onto them; do not lose any fact."
        if kind == "custom" {
            agentSelection = grounded; bar.isHidden = false
            setPlaceholder("Your question about the hued lines — Enter sends")
            ask.window?.makeFirstResponder(ask); return
        }
        askAgent(selection: grounded, question: presets[kind] ?? kind)
    }
    /// The answer as plain text (markdown kept), every reply in the topic, for the clipboard.
    func copyReply() {
        let t = lastReply.map { m -> String in
            let who = m["who"] as? String ?? "", tx = m["text"] as? String ?? ""
            return who == "you" ? "> " + tx : tx
        }.joined(separator: "\n\n")
        guard !t.isEmpty else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(t, forType: .string)
        mic.stringValue = "Answer copied to the clipboard."; setPlaceholder(mic.stringValue)
    }
    func showReply(_ r: [String: Any], reveal: Bool = true) {
        let hist = r["hist"] as? [[String: Any]] ?? []
        if hist.isEmpty { replyPanel.isHidden = true; return }
        if reveal && !viewerMode { replyPanel.isHidden = false }
        if let sv = replyPanel.superview {
            layoutReply(in: sv.bounds)
        }
        lastReply = hist
        guard replyLoaded else { pendingReply = r; return }
        if let j = try? JSONSerialization.data(withJSONObject: r), let js = String(data: j, encoding: .utf8) {
            replyWeb.evaluateJavaScript("render(\(js))")
        }
    }
    /// A ▶ link in a reply: play that film at that second on the glass.
    func playFilm(_ film: String, at t: Double) {
        var c = URLComponents(string: base + "/play")!
        c.queryItems = [URLQueryItem(name: "film", value: film), URLQueryItem(name: "t", value: String(t))]
        expectAnswer = true
        replyPanel.isHidden = true          // the film takes the glass; ⌥R brings the conversation back
        URLSession.shared.dataTask(with: c.url!) { [weak self] d, _, _ in
            if let d, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let e = j["error"] as? String {
                DispatchQueue.main.async { self?.mic.stringValue = e; self?.setPlaceholder(e) }
            }
        }.resume()
    }

    /// ASK mode's single line: the sentence being spoken, the word lit.
    let subtitle = NSTextField(wrappingLabelWithString: "")
    /// Ask mode (the mirror) by default; ⌥E switches to the editor (full transcript, select, trim, keep).
    var editorMode = UserDefaults.standard.bool(forKey: "editorMode")
    var viewerMode = false   // never restored at launch: Mirror boots as the glass, not an empty player
    @objc func toggleViewer() {
        viewerMode.toggle(); UserDefaults.standard.set(viewerMode, forKey: "viewerMode")
        if !viewerMode { bar.isHidden = false }
        if let sv = view.superview { layout(in: sv.bounds) }
    }
    @objc func toggleEditor() {
        editorMode.toggle(); UserDefaults.standard.set(editorMode, forKey: "editorMode")
        continuous = editorMode            // the mirror answers with the passage and stops; the editor plays on
        player.player?.actionAtItemEnd = continuous ? .advance : .pause
        if let sv = view.superview { layout(in: sv.bounds) }
        litLine = -2; paintLines(lastFT)
        mic.stringValue = editorMode ? "Editor — select, trim ([ ] { }), ⌥P preview, ⌥S keep · ⌥E back to the mirror"
                                     : "Mirror — ask anything · ⇧→ next answer · ⌥E editor"
        setPlaceholder(mic.stringValue)
    }
    let sideScroll = NSScrollView()
    let sideText = WordTextView()
    /// The ask field: a frosted capsule you can click, type into, or just talk to.
    let bar = NSVisualEffectView()
    let dot = NSView()
    let ask = NSTextField()
    let mic = NSTextField(wrappingLabelWithString: "")     // status text, shown as the field's placeholder
    let heard = NSTextField(wrappingLabelWithString: "")   // clip audio heard by the mic (kept, not shown)
    lazy var askDelegate = AskDelegate(stage: self)
    lazy var linkDelegate = LineLinkDelegate(stage: self)
    var addr = ""
    var timer: Timer?
    var boundary: Any?
    let base = "http://127.0.0.1:8790"

    static func glass(_ v: NSVisualEffectView, radius: CGFloat) {
        v.material = .hudWindow; v.blendingMode = .withinWindow; v.state = .active
        v.wantsLayer = true; v.layer?.cornerRadius = radius; v.layer?.masksToBounds = true
        v.layer?.borderWidth = 0.5; v.layer?.borderColor = NSColor.white.withAlphaComponent(0.25).cgColor
    }

    init() {
        Self.glass(view, radius: 16)
        view.isHidden = true
        player.controlsStyle = .inline; player.videoGravity = .resizeAspect
        player.showsFullScreenToggleButton = false
        player.player = AVQueuePlayer()
        player.wantsLayer = true; player.layer?.cornerRadius = 11; player.layer?.masksToBounds = true
        caption.textColor = .white
        caption.font = .systemFont(ofSize: 15, weight: .medium)
        caption.maximumNumberOfLines = 3
        caption.lineBreakMode = .byWordWrapping
        view.addSubview(player)
        Self.glass(side, radius: 12)
        side.material = .underWindowBackground
        sideScroll.drawsBackground = false; sideScroll.hasVerticalScroller = true; sideScroll.autohidesScrollers = true
        sideText.isEditable = false; sideText.isSelectable = true; sideText.drawsBackground = false
        sideText.textContainerInset = NSSize(width: 8, height: 8)
        sideText.isVerticallyResizable = true; sideText.autoresizingMask = [.width]
        sideText.textContainer?.widthTracksTextView = true
        sideScroll.documentView = sideText
        // a clear, always-visible selection, and ⌘F search inside the transcript
        sideText.selectedTextAttributes = [.backgroundColor: NSColor.systemBlue.withAlphaComponent(0.55), .foregroundColor: NSColor.white]
        sideText.usesFindBar = true; sideText.isIncrementalSearchingEnabled = true
        sideText.delegate = linkDelegate
        // the ray-graph editor's mouse: click = play from that word (and set the start point),
        // shift-click = select start point → this word, drag = select; selections snap to whole words
        sideText.onClick = { [weak self] c in self?.playFromChar(c) }
        sideText.onSelect = { [weak self] r in self?.selectionMade(r) }
        side.addSubview(caption); side.addSubview(sideScroll)
        view.addSubview(side)
        Self.glass(replyPanel, radius: 16); replyPanel.isHidden = true
        replyPanel.addSubview(replyWeb)
        if let dir = Bundle.main.resourceURL?.appendingPathComponent("web") {
            replyWeb.loadFileURL(dir.appendingPathComponent("reply.html"), allowingReadAccessTo: dir)
        }
        subtitle.textColor = .white; subtitle.font = .systemFont(ofSize: 17, weight: .medium)
        subtitle.maximumNumberOfLines = 2; subtitle.alignment = .center; subtitle.lineBreakMode = .byWordWrapping
        view.addSubview(subtitle)
        player.addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(clickVideo)))

        Self.glass(bar, radius: 20)
        dot.wantsLayer = true; dot.layer?.cornerRadius = 4
        dot.layer?.backgroundColor = NSColor.systemGray.cgColor
        ask.isBordered = false; ask.drawsBackground = false; ask.focusRingType = .none
        ask.font = .systemFont(ofSize: 15); ask.textColor = .white
        ask.delegate = askDelegate
        bar.addSubview(dot); bar.addSubview(ask)
        setPlaceholder("Ask anything — type, or just talk")
        setupTransport()
        // Launch = the mirror: glass over your screen, nothing playing. Video only when you ask.
        // (⌥L resumes where you were, ⌥W plays the films in order.)
        NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.playlistMode else { return }
            self.episode(self.epIndex + 1)
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.poll() }
        startKaraoke()
    }
    @objc func clickVideo() { togglePlay() }
    func setPlaceholder(_ t: String) {
        ask.placeholderAttributedString = NSAttributedString(string: t,
            attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.55), .font: NSFont.systemFont(ofSize: 15)])
    }
    /// Professional layout: the video uses the whole mirror width (aspect-fit), then the
    /// transport row (prev · play/pause · next · title · time), then the sentence, then the ask field.
    let prevB = NSButton(), playB = NSButton(), nextB = NSButton(), closeB = NSButton(), tvB = NSButton(), copyB = NSButton(), dockB = NSButton()
    let title = NSTextField(labelWithString: ""), clock = NSTextField(labelWithString: "")
    func setupTransport() {
        for (bt, sym, act) in [(prevB, "backward.end.fill", #selector(prevAnswer)), (playB, "pause.fill", #selector(clickVideo)),
                               (nextB, "forward.end.fill", #selector(nextAnswer))] {
            bt.image = NSImage(systemSymbolName: sym, accessibilityDescription: nil)
            bt.isBordered = false; bt.contentTintColor = .white; bt.target = self; bt.action = act
            view.addSubview(bt)
        }
        closeB.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Close video")
        closeB.isBordered = false; closeB.contentTintColor = .white; closeB.target = self; closeB.action = #selector(closeVideo)
        closeB.toolTip = "Back to the mirror (Esc)"; view.addSubview(closeB)
        copyB.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: "Copy transcript")
        copyB.isBordered = false; copyB.contentTintColor = .white; copyB.target = self; copyB.action = #selector(copyTranscript)
        copyB.toolTip = "Copy the file path + the full transcript to the clipboard"; view.addSubview(copyB)
        dockB.isBordered = false; dockB.contentTintColor = .white; dockB.target = self; dockB.action = #selector(toggleDock)
        view.addSubview(dockB); setDockIcon()
        tvB.image = NSImage(systemSymbolName: "play.rectangle.fill", accessibilityDescription: "Show video")
        tvB.isBordered = false; tvB.contentTintColor = .white; tvB.target = self; tvB.action = #selector(showVideo)
        tvB.toolTip = "Show the video again"; bar.addSubview(tvB)
        prevB.toolTip = "Previous answer (⇧←)"; nextB.toolTip = "Next answer (⇧→)"; playB.toolTip = "Play / pause (click the video)"
        for l in [title, clock] { l.textColor = .white.withAlphaComponent(0.75); l.font = .systemFont(ofSize: 12, weight: .medium); l.lineBreakMode = .byTruncatingTail; view.addSubview(l) }
        clock.alignment = .left; clock.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
    }
    @objc func closeVideo() {
        player.player?.pause(); view.isHidden = true; expectAnswer = false; if let sv = view.superview { layout(in: sv.bounds) }
        bar.isHidden = true; ask.stringValue = ""; ask.window?.makeFirstResponder(ask.window?.contentView)
        if let sv = view.superview { layout(in: sv.bounds) }
    }
    @objc func showVideo() {
        if player.player?.currentItem == nil { startPlaylist(); return }
        view.isHidden = false; bar.isHidden = false; player.player?.play()
        if let sv = view.superview { layout(in: sv.bounds) }
    }
    @objc func prevAnswer() { if playlistMode { episode(epIndex - 1) } else { expectAnswer = true; call("/step?d=-1") } }
    @objc func nextAnswer() { if playlistMode { episode(epIndex + 1) } else { expectAnswer = true; call("/step?d=1") } }

    // ── The playlist: Mirror opens playing Energy from the Vacuum, episode by episode ──
    var playlist: [[String: Any]] = [], epIndex = 0, playlistMode = false, expectAnswer = false
    let films = "http://cloudcitymacmini:8796"
    func startPlaylist(_ prefix: String = "eftv-") {
        guard let u = URL(string: "\(films)/list/\(prefix)") else { return }
        URLSession.shared.dataTask(with: u) { d, _, _ in
            let list = (d.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [[String: Any]]) ?? []
            DispatchQueue.main.async {
                guard !list.isEmpty else { self.setPlaceholder("The Mini's film server isn't answering — ask anything meanwhile"); return }
                self.playlist = list
                let saved = UserDefaults.standard.integer(forKey: "playlistIndex")
                self.episode(saved)
            }
        }.resume()
    }
    func episode(_ k: Int) {
        guard !playlist.isEmpty else { startPlaylist(); return }
        epIndex = (k % playlist.count + playlist.count) % playlist.count
        UserDefaults.standard.set(epIndex, forKey: "playlistIndex")
        let e = playlist[epIndex]
        let stem = e["stem"] as? String ?? ""
        let src = "\(films)/film/" + (stem.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? stem)
        guard let url = URL(string: src) else { return }
        let a: [String: Any] = ["film_src": src, "guest": "Energy from the Vacuum", "work": e["title"] as? String ?? stem, "head": true, "text": ""]
        play(a, url: url, addr: "", n: playlist.count, i: epIndex)
        playlistMode = true
        title.stringValue = "Energy from the Vacuum — \(e["title"] as? String ?? stem)  ·  \(epIndex + 1) of \(playlist.count)"
        prefix = ""; caption.stringValue = "Loading the transcript…"
        loadWords(stem, for: epIndex)
    }
    /// The episode's whole transcript (word-timed) → sentence-sized lines the karaoke follows.
    func loadWords(_ stem: String, for ep: Int) {
        let st = stem.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? stem
        guard let u = URL(string: "\(films)/words/\(st)") else { return }
        URLSession.shared.dataTask(with: u) { d, _, _ in
            let ws = ((d.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any])?["words"] as? [[String: Any]]) ?? []
            var lines: [[String: Any]] = [], cur: [(String, Double, Double)] = []
            func flush() {
                guard let f = cur.first, let l = cur.last else { return }
                lines.append(["t0": f.1, "t1": l.2, "cut": false, "verified": true,
                              "text": cur.map { $0.0 }.joined(separator: " "),
                              "words": cur.map { [$0.0, $0.1 - f.1, $0.2 - f.1] as [Any] }])
                cur = []
            }
            for w in ws {
                guard let t = w["word"] as? String, let a = w["start"] as? Double, let b = w["end"] as? Double else { continue }
                if let l = cur.last, a - l.2 > 1.5 { flush() }          // a pause ends a line
                cur.append((t, a, b))
                if Self.ends(t) && cur.count >= 4 || cur.count >= 18 { flush() }
            }
            flush()
            DispatchQueue.main.async {
                guard self.playlistMode, self.epIndex == ep else { return }
                if lines.isEmpty { self.caption.stringValue = "No transcript for this episode yet"; return }
                self.parts = [self.parts.first ?? [:]] + lines
                self.currentPart = -1; self.caption.stringValue = ""
                // the whole episode's transcript into the sidebar
                self.filmKey = "ep:" + stem; self.litLine = -2
                self.filmLines = lines.compactMap { l in
                    guard let a = l["t0"] as? Double, let b = l["t1"] as? Double, let t = l["text"] as? String else { return nil }
                    let ws = (l["words"] as? [[Any]] ?? []).compactMap { ($0.count > 1 ? $0[1] as? Double : nil).map { a + $0 } }
                    return (a, b, t, ws) }
                self.paintLines(-1)
            }
        }.resume()
    }
    func layout(in b: NSRect) {
        let m: CGFloat = 14, barH: CGFloat = 40, rowH: CGFloat = 28, top = b.height - 20
        tvB.isHidden = !view.isHidden
        dot.frame = NSRect(x: 16, y: 16, width: 8, height: 8)
        if view.isHidden {      // nothing playing: the ask capsule alone, full width at the bottom
            bar.frame = NSRect(x: m, y: m, width: b.width - 2 * m, height: barH)
        } else {
            // One frosted panel, full height: video column on the left (ask capsule under it),
            // transcript sidebar on the right, top to bottom.
            view.frame = NSRect(x: m, y: m, width: b.width - 2 * m, height: max(160, top - m))
            let w = view.frame.width, h = view.frame.height
            let colW: CGFloat, base: CGFloat     // video column width; where the ask bar sits (view coords)
            side.isHidden = !editorMode
            subtitle.isHidden = editorMode
            if !editorMode {     // ASK mode: the mirror — the video, one line of what is said, the ask capsule
                side.frame = .zero
                colW = w - 12; base = 6 + 46      // transport sits just above the ask capsule
            } else if dockBottom {      // transcript along the bottom, ~800 px (400 pt) tall, full width; video above
                let th = min(400, max(160, h * 0.55))
                side.frame = NSRect(x: 6, y: 6, width: w - 12, height: th)
                colW = w - 12; base = th + 12
            } else {
                let sideW = min(380, max(200, w * 0.32))
                side.frame = NSRect(x: w - sideW - 6, y: 6, width: sideW, height: h - 12)
                colW = w - sideW - 18; base = 6
            }
            caption.frame = NSRect(x: 10, y: side.frame.height - 48, width: side.frame.width - 20, height: 42)
            sideScroll.frame = NSRect(x: 0, y: 0, width: side.frame.width, height: side.frame.height - 48)
            sideText.frame.size.width = sideScroll.contentSize.width
            bar.frame = NSRect(x: m + 6, y: m + (editorMode ? base : 6), width: colW, height: barH)
            let ry = base + (editorMode ? barH + 6 : 0)
            // Transport packed tight on the left, clock after it (never over a button),
            // copy and close hard against the right edge.
            prevB.frame = NSRect(x: 4, y: ry, width: 26, height: rowH)
            playB.frame = NSRect(x: 30, y: ry, width: 26, height: rowH)
            nextB.frame = NSRect(x: 56, y: ry, width: 26, height: rowH)
            clock.frame = NSRect(x: 88, y: ry + 6, width: 104, height: 16)
            closeB.frame = NSRect(x: colW - 22, y: ry, width: 24, height: rowH)
            copyB.frame = NSRect(x: colW - 48, y: ry, width: 24, height: rowH)
            dockB.frame = NSRect(x: colW - 74, y: ry, width: 24, height: rowH)
            title.frame = NSRect(x: 196, y: ry + 6, width: max(40, colW - 196 - 80), height: 16)
            title.isHidden = colW - 196 - 80 < 60
            // ASK mode is a plain viewer: the video, the spoken line under it, the ask capsule. No buttons,
            // no title, no clock, no player bar (keys still work: K, ⇧←/⇧→, ⌥E). The editor has them all.
            for c in [prevB, playB, nextB, clock, title, closeB, copyB, dockB] as [NSView] { c.isHidden = !editorMode }
            if !editorMode { title.isHidden = true }
            player.controlsStyle = editorMode ? .inline : .floating   // ask mode: the timeline appears when the pointer is on the video
            let row: CGFloat = editorMode ? rowH + 4 : 0
            let sub: CGFloat = editorMode ? 0 : 54
            subtitle.frame = NSRect(x: 14, y: ry + row + 2, width: colW - 16, height: 50)
            player.frame = NSRect(x: 8, y: ry + row + sub, width: colW - 4, height: max(60, h - (ry + row + sub) - 8))
        }
        ask.frame = NSRect(x: 34, y: 10, width: bar.frame.width - 80, height: 20)
        // VIEWER mode (⌥V): the video player and nothing else — fills the glass, timeline on hover.
        subtitle.isHidden = viewerMode || editorMode
        if viewerMode {
            bar.isHidden = true; side.isHidden = true; replyPanel.isHidden = true
            for c in [prevB, playB, nextB, clock, title, closeB, copyB, dockB, caption] as [NSView] { c.isHidden = true }
            player.controlsStyle = .floating
            player.frame = view.bounds.insetBy(dx: 6, dy: 6)
        }
        tvB.frame = NSRect(x: bar.frame.width - 40, y: 6, width: 28, height: 28)
    }
    func startTyping(_ c: String, in w: NSWindow?) {
        bar.isHidden = false
        w?.makeFirstResponder(ask)
        ask.stringValue += c
        ask.currentEditor()?.selectedRange = NSRange(location: ask.stringValue.count, length: 0)
    }
    /// A question is on its way: fade the current clip (picture + sound) out over ~0.6 s and pause,
    /// so it is clear something new is coming. play() fades the answer back in.
    var fadeTimer: Timer?
    func fadeOutForAsk() {
        guard let p = player.player, !view.isHidden else { return }
        fadeTimer?.invalidate()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.6; view.animator().alphaValue = 0.15 }
        let v0 = p.volume; var k = 0
        fadeTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] t in
            k += 1; p.volume = max(0, v0 * (1 - Float(k) / 12))
            if k >= 12 { t.invalidate(); p.pause(); self?.fadeTimer = nil }
        }
    }
    var agentSelection: String?
    var firstPoll = true
    func askAgent(selection: String, question: String) {
        var c = URLComponents(string: base + "/agent")!
        c.queryItems = [URLQueryItem(name: "sel", value: selection), URLQueryItem(name: "q", value: question)]
        URLSession.shared.dataTask(with: c.url!).resume()
        replyT = -1   // show the "Thinking…" panel as soon as the host has it
        mic.stringValue = "Asking Claude about your selection…"; setPlaceholder(mic.stringValue)
    }
    func submit() {
        let q = ask.stringValue.trimmingCharacters(in: .whitespaces)
        if agentSelection == nil, !replyPanel.isHidden, !q.isEmpty {    // a follow-up in the open topic
            ask.stringValue = ""; ask.window?.makeFirstResponder(ask.window?.contentView)
            askAgent(selection: "", question: q); return
        }
        if let sel = agentSelection {      // a question about a selection → Claude
            agentSelection = nil; ask.stringValue = ""
            ask.window?.makeFirstResponder(ask.window?.contentView)
            askAgent(selection: sel, question: q); return
        }
        expectAnswer = true
        ask.stringValue = ""
        ask.window?.makeFirstResponder(ask.window?.contentView)
        guard !q.isEmpty, let e = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return }
        mic.stringValue = "Asking: \(q)"
        fadeOutForAsk()
        call("/ask?q=" + e)
    }
    func call(_ path: String) {
        guard let u = URL(string: base + path) else { return }
        URLSession.shared.dataTask(with: u).resume()
    }
    func seek(_ d: Double) {
        guard let p = player.player else { return }
        p.seek(to: CMTime(seconds: max(0, p.currentTime().seconds + d), preferredTimescale: 600))
    }
    func togglePlay() { guard let p = player.player else { return }; p.rate == 0 ? p.play() : p.pause() }
    func poll() {
        let playing = (player.player?.rate ?? 0) > 0 ? "1" : "0"
        guard let u = URL(string: base + "/state?from=mirror&playing=" + playing) else { return }
        URLSession.shared.dataTask(with: u) { [weak self] d, _, _ in
            guard let self else { return }
            guard let d, let s = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else {
                DispatchQueue.main.async { self.mic.stringValue = "Starting…"; self.setPlaceholder("Starting…") }
                return
            }
            if let r = s["reply"] as? [String: Any], let rt = r["t"] as? Double, rt != self.replyT {
                self.replyT = rt; DispatchQueue.main.async { self.showReply(r) }
            }
            let partial = s["partial"] as? String ?? ""
            let pending = (s["pending"] as? [String] ?? []).joined(separator: " ")
            let status = s["status"] as? String ?? ""
            let hp = s["heard_partial"] as? String ?? ""
            let hl = (s["heard"] as? [String] ?? []).suffix(2).joined(separator: " ")
            let heardLine = hp.isEmpty ? hl : hp
            DispatchQueue.main.async { self.heard.stringValue = heardLine }
            let line = !partial.isEmpty ? partial
                     : status == "asking" ? "Finding the moment…"
                     : status == "thinking" ? "Asking the agent about your selection…"
                     : !pending.isEmpty ? pending + "   ⏎"
                     : status == "listening" ? "Ask anything — type, or just talk" : status
            DispatchQueue.main.async {
                if !self.mic.stringValue.hasPrefix("Asking:") || status == "asking" || !partial.isEmpty { self.mic.stringValue = line }
                self.setPlaceholder(self.mic.stringValue)
                let c: NSColor = !partial.isEmpty ? .systemRed : status == "asking" ? .systemOrange
                               : status == "listening" ? .systemGreen : .systemGray
                self.dot.layer?.backgroundColor = c.cgColor
            }
            guard let a = s["answer"] as? [String: Any], let ad = a["addr"] as? String, ad != self.addr,
                  let src = a["src"] as? String, let url = URL(string: src) else { return }
            if self.firstPoll { self.firstPoll = false; self.addr = ad; return }   // a ▶ left over from before launch never auto-plays
            if !self.expectAnswer && (a["kind"] as? String) != "play" { return }   // ▶ links always play; otherwise only answers to what YOU asked here; otherwise the playlist stays
            DispatchQueue.main.async { self.play(a, url: url, addr: ad, n: (s["answers"] as? [Any])?.count ?? 0,
                                                 i: s["index"] as? Int ?? 0) }
        }.resume()
    }
    /// One answer = the moment you asked for + the rest of that film queued behind it, played
    /// gaplessly as one video. Nothing is swapped in until you ask again.
    var parts: [[String: Any]] = []
    var items: [AVPlayerItem] = []
    func play(_ a: [String: Any], url: URL, addr: String, n: Int, i: Int) {
        replyPanel.isHidden = true   // the film takes the glass; ⌥R brings the conversation back
        self.addr = addr
        current = a.filter { !($0.value is NSNull) }
        playlistMode = false
        guard let p = player.player as? AVQueuePlayer else { return }
        if let b = boundary { p.removeTimeObserver(b); boundary = nil }
        fadeTimer?.invalidate(); fadeTimer = nil
        p.pause(); p.removeAllItems(); p.volume = 1
        view.alphaValue = 0
        NSAnimationContext.runAnimationGroup { $0.duration = 0.4; view.animator().alphaValue = 1 }
        var first = a; first["src"] = url.absoluteString
        parts = [first] + (a["follow"] as? [[String: Any]] ?? [])
        // The FULL film from the Mini when it has it (context, seek anywhere); else the clips, queued.
        filmMode = false
        if let fs = a["film_src"] as? String, let fu = URL(string: fs) {
            filmMode = true; items = [AVPlayerItem(url: fu)]
        } else {
            items = parts.compactMap { ($0["src"] as? String).flatMap(URL.init(string:)).map { AVPlayerItem(url: $0) } }
        }
        for it in items { p.insert(it, after: nil) }
        // The full film comes from the Mini. If it shows no picture within 5 s, say so and play
        // the clip from this Mac instead of sitting on a blank player.
        if filmMode {
            let want = addr
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
                guard let self, self.addr == want, self.filmMode, let it = p.currentItem else { return }
                if it.status == .readyToPlay && it.presentationSize != .zero { return }
                let local = self.parts.compactMap { ($0["src"] as? String).flatMap(URL.init(string:)) }
                guard !local.isEmpty else { self.mic.stringValue = "The full film isn't reachable (Mini) and no clip is on this Mac"; self.setPlaceholder(self.mic.stringValue); return }
                self.filmMode = false; p.pause(); p.removeAllItems()
                self.items = local.map { AVPlayerItem(url: $0) }
                for x in self.items { p.insert(x, after: nil) }
                self.setPart(0); p.play()
                self.mic.stringValue = "Full film not reachable — playing the clip from this Mac"; self.setPlaceholder(self.mic.stringValue)
            }
        }
        p.actionAtItemEnd = continuous ? .advance : .pause
        let who = a["guest"] as? String ?? ""
        if let g = a["voice"] as? String, let wk = a["work"] as? String { loadFilmTranscript(guest: g, work: wk) }
        else { filmKey = ""; filmLines = []; litLine = -2 }   // playlist episode: loadWords fills it
        let head = (a["head"] as? Bool ?? false) ? "on camera" : "voice-over"
        title.stringValue = "\(who) — \(a["work"] as? String ?? "")  ·  answer \(i + 1) of \(n)"
        // Always say WHICH film this is and why it is playing — a jump to another film is never silent.
        let film = (a["work"] as? String ?? "").replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
        let q = (a["question"] as? String).map { " for “\($0)”" } ?? ""
        let at = (a["t0"] as? Double).map { String(format: " @ %d:%02d", Int($0) / 60, Int($0) % 60) } ?? ""
        let moved = (a["moved_from"] as? String) != nil ? " · film corrected" : ""
        prefix = "\(who) · \(film)\(at)\nanswer \(i + 1)/\(n)\(q) · \(head)\((a["film_src"] as? String) != nil ? " · full film" : "")\(moved)"
        setPart(0)
        view.isHidden = false; bar.isHidden = false
        if let sv = view.superview { layout(in: sv.bounds) }
        // Start where the asked words are spoken (the start of that sentence), else at a whole sentence.
        var t = 0.0
        if wordTimes.count == words.count, !words.isEmpty {
            if let at = a["at"] as? Int, at < words.count { t = wordTimes[sentence(at: at).0].0 }
            else if let k = (1..<max(1, words.count / 3)).first(where: { Self.ends(words[$0 - 1]) }) { t = wordTimes[k].0 }
        }
        var start = max(0, t - 0.15) + (filmMode ? clipT0 : 0)
        if (a["kind"] as? String) == "play", let t0 = a["t0"] as? Double { start = max(0, t0 - 1) }   // ▶ link: exactly that second
        if !editorMode, filmMode, let t1 = a["t1"] as? Double, t1 > clipT0 {   // the mirror shows THE passage, then stops
            if let b = boundary { p.removeTimeObserver(b) }
            boundary = p.addBoundaryTimeObserver(forTimes: [NSValue(time: CMTime(seconds: t1 + 0.6, preferredTimescale: 600))], queue: .main) { [weak self] in
                guard let self, !self.editorMode else { return }
                p.pause(); self.mic.stringValue = "⇧→ next answer · Space/type to ask again · ⌥E open this in the editor"
                self.setPlaceholder(self.mic.stringValue)
            }
        }
        Task { @MainActor in
            if start > 0 { await p.seek(to: CMTime(seconds: start, preferredTimescale: 600)) }
            p.play()
        }
    }
    /// Load words + timing for part k of the queue (called when the queue moves on).
    func setPart(_ k: Int) {
        guard k < parts.count else { return }
        currentPart = k
        let a = parts[k]
        words = (a["text"] as? String ?? "").split(separator: " ").map(String.init)
        let wt = (a["words"] as? [[Any]] ?? []).compactMap { r -> (String, Double, Double)? in
            guard r.count == 3, let w = r[0] as? String, let t0 = r[1] as? Double, let t1 = r[2] as? Double else { return nil }
            return (w, t0, t1)
        }
        if !wt.isEmpty && wt.count != words.count { words = wt.map { $0.0 } }
        wordTimes = wt.map { ($0.1, $0.2) }
        verified = a["verified"] as? Bool ?? false
        clipCut = a["cut"] as? Bool ?? true; clipT0 = a["t0"] as? Double ?? 0; clipT1 = a["t1"] as? Double ?? 0
        paint(-1)
    }
    var currentPart = 0
    var filmMode = false

    // ── Sidebar: the WHOLE film's transcript (host /transcript), the spoken line lit, click a line to go there ──
    var filmLines: [(Double, Double, String, [Double])] = [], filmKey = "", litLine = -2
    func loadFilmTranscript(guest: String, work: String) {
        let key = guest + "/" + work
        guard key != filmKey else { return }
        filmKey = key; filmLines = []; litLine = -2
        var c = URLComponents(string: base + "/transcript")!
        c.queryItems = [URLQueryItem(name: "guest", value: guest), URLQueryItem(name: "work", value: work)]
        URLSession.shared.dataTask(with: c.url!) { [weak self] d, _, _ in
            guard let self, let d, let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  let ls = j["lines"] as? [[String: Any]] else { return }
            let lines = ls.compactMap { l -> (Double, Double, String, [Double])? in
                guard let a = l["t0"] as? Double, let b = l["t1"] as? Double, let t = l["text"] as? String else { return nil }
                return (a, b, t, (l["w"] as? [Double]) ?? []) }
            DispatchQueue.main.async { guard self.filmKey == key else { return }; self.filmLines = lines; self.paintLines(-1) }
        }.resume()
    }
    /// Film time of the playhead: clips play from their own 0, the full film plays in film time.
    func filmTime(_ t: Double) -> Double { filmMode || !clipCut ? t : clipT0 + t }
    var litWord = -2
    var lineRanges: [NSRange] = [], builtKey = ""
    let ps: NSParagraphStyle = { let p = NSMutableParagraphStyle(); p.paragraphSpacing = 10; p.lineSpacing = 3; return p }()
    func lineAttrs(_ i: Int, k: Int) -> [NSAttributedString.Key: Any] {
        [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor.white.withAlphaComponent(i < k ? 0.5 : 0.7),
         .paragraphStyle: ps]
    }
    /// Draw the whole transcript ONCE per film; afterwards only the spoken line is restyled,
    /// so a selection you are making is never wiped.
    func buildTranscript() {
        let t = NSMutableAttributedString(); lineRanges = []
        // One uninterrupted stream of text, like the ray-graph editor: no times, no line breaks —
        // select from any word to any word. (A long pause in speech starts a new paragraph.)
        for (i, l) in filmLines.enumerated() {
            if i > 0 {
                let gap = l.0 - filmLines[i - 1].1
                t.append(NSAttributedString(string: gap > 4 ? "\n" : " ", attributes: lineAttrs(i, k: Int.max)))
            }
            let r = NSRange(location: t.length, length: (l.2 as NSString).length)
            t.append(NSAttributedString(string: l.2, attributes: lineAttrs(i, k: Int.max)))
            lineRanges.append(r)
        }
        sideText.linkTextAttributes = [.cursor: NSCursor.pointingHand]
        sideText.textStorage?.setAttributedString(t)
        builtKey = filmKey; litLine = -2; litWord = -2
    }
    func paintLines(_ ft: Double) {
        guard !filmLines.isEmpty, let ts = sideText.textStorage else { return }
        if builtKey != filmKey || lineRanges.count != filmLines.count { buildTranscript() }
        let k = filmLines.lastIndex(where: { $0.0 <= ft + 0.05 }) ?? -1
        var wk = -1
        if k >= 0 {    // karaoke inside the line: the word by its share of the line's time
            let l = filmLines[k], ws = l.2.split(separator: " ")
            let f = min(1, max(0, (ft - l.0) / max(0.1, l.1 - l.0)))
            let total = Double(ws.reduce(0) { $0 + $1.count + 1 }); var acc = 0.0
            wk = ws.count - 1
            for (i, w) in ws.enumerated() { acc += Double(w.count + 1); if f * total < acc { wk = i; break } }
            if l.3.count == ws.count { wk = max(0, (l.3.lastIndex(where: { $0 <= ft + 0.05 }) ?? 0)) }   // real word times
        }
        if k == litLine && wk == litWord { return }
        if !editorMode, k >= 0 {        // the mirror: just the sentence being said, word lit
            let ws = filmLines[k].2.split(separator: " ").map(String.init)
            let t = NSMutableAttributedString()
            let ps = NSMutableParagraphStyle(); ps.alignment = .center
            for (j, w) in ws.enumerated() {
                var at: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 17, weight: .medium), .paragraphStyle: ps,
                    .foregroundColor: NSColor.white.withAlphaComponent(j <= wk ? 1 : 0.7)]
                if j == wk { at[.foregroundColor] = NSColor.systemYellow }
                t.append(NSAttributedString(string: w + " ", attributes: at))
            }
            subtitle.attributedStringValue = t
        }
        let lineChanged = k != litLine
        ts.beginEditing()
        if lineChanged && litLine >= 0 && litLine < lineRanges.count { ts.setAttributes(lineAttrs(litLine, k: k), range: lineRanges[litLine]) }
        if k >= 0 {
            let r = lineRanges[k], ns = filmLines[k].2 as NSString, link = "goto:\(filmLines[k].0)"
            ts.setAttributes([.font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor.white.withAlphaComponent(0.85), .backgroundColor: NSColor.systemYellow.withAlphaComponent(0.12),
                              .paragraphStyle: ps], range: r)
            var loc = 0, j = 0
            for w in ns.components(separatedBy: " ") {
                let wr = NSRange(location: r.location + loc, length: (w as NSString).length)
                if j <= wk { ts.addAttribute(.foregroundColor, value: NSColor.white, range: wr) }
                if j == wk { ts.addAttributes([.foregroundColor: NSColor.systemYellow,   // same font: colour only, never reflows
                                               .underlineStyle: NSUnderlineStyle.thick.rawValue, .underlineColor: NSColor.systemYellow], range: wr) }
                loc += wr.length + 1; j += 1
            }
        }
        ts.endEditing()
        litLine = k; litWord = wk
        // keep the spoken line in the MIDDLE — unless you are selecting text in the sidebar
        if k >= 0, lineChanged, !userInSidebar, let lm = sideText.layoutManager, let tc = sideText.textContainer {
            lm.ensureLayout(for: tc)
            let rr = lm.boundingRect(forGlyphRange: lm.glyphRange(forCharacterRange: lineRanges[k], actualCharacterRange: nil), in: tc)
            let vis = sideScroll.contentView.bounds.height
            let y = max(0, min(rr.midY + sideText.textContainerInset.height - vis / 2, sideText.frame.height - vis))
            sideScroll.contentView.scroll(to: NSPoint(x: 0, y: y)); sideScroll.reflectScrolledClipView(sideScroll.contentView)
        }
    }
    /// Transcript as a right sidebar or a bottom bar (⌥B or the dock button). Remembered.
    var dockBottom = UserDefaults.standard.bool(forKey: "transcriptBottom")
    func setDockIcon() {
        dockB.image = NSImage(systemSymbolName: dockBottom ? "rectangle.righthalf.inset.filled" : "rectangle.bottomhalf.inset.filled",
                              accessibilityDescription: "Move transcript")
        dockB.toolTip = dockBottom ? "Transcript to the right side (⌥B)" : "Transcript to the bottom (⌥B)"
    }
    @objc func toggleDock() {
        dockBottom.toggle(); UserDefaults.standard.set(dockBottom, forKey: "transcriptBottom"); setDockIcon()
        if let w = view.window, dockBottom, w.frame.height < 760 {   // room for video + 400 pt of transcript
            var f = w.frame; let vis = w.screen?.visibleFrame ?? f
            f.size.height = min(vis.height, 820); f.origin.y = max(vis.minY, f.maxY - f.size.height); w.setFrame(f, display: true)
        }
        if let sv = view.superview { layout(in: sv.bounds) }
        litLine = -2; paintLines(lastFT)
    }

    // ── Resume: Mirror reopens on the answer and second you were at ──
    var current: [String: Any]? = nil, lastFT = 0.0, lastSave = Date.distantPast
    func savePlace(_ ft: Double) {
        lastFT = ft
        guard Date().timeIntervalSince(lastSave) > 2 else { return }
        lastSave = Date()
        let d = UserDefaults.standard
        d.set(player.player?.currentTime().seconds ?? 0, forKey: "resumeTime")
        d.set(playlistMode, forKey: "resumePlaylist")
        if !playlistMode, let a = current, JSONSerialization.isValidJSONObject(a),
           let j = try? JSONSerialization.data(withJSONObject: a) { d.set(j, forKey: "resumeAnswer") }
    }
    func resumePlace() -> Bool {
        let d = UserDefaults.standard, t = d.double(forKey: "resumeTime")
        guard t > 0 else { return false }
        let seekBack = { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                self?.player.player?.seek(to: CMTime(seconds: t, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
                self?.player.player?.play()
            }
        }
        if d.bool(forKey: "resumePlaylist") { startPlaylist(); seekBack(); return true }
        guard let j = d.data(forKey: "resumeAnswer"), let a = try? JSONSerialization.jsonObject(with: j) as? [String: Any],
              let src = a["src"] as? String, let url = URL(string: src) else { return false }
        play(a, url: url, addr: a["addr"] as? String ?? "resume", n: 1, i: 0); seekBack()
        mic.stringValue = "Back where you were"; setPlaceholder(mic.stringValue)
        return true
    }

    // ── Trim the selection word by word, and preview just the selection (like the editor) ──
    func trimSelection(start: Int, end: Int) {
        var r = sideText.selectedRange()
        guard r.length > 0 else { return }
        let ns = sideText.string as NSString
        func step(_ at: Int, _ d: Int) -> Int {   // move to the next/previous word boundary
            var i = at
            if d > 0 { while i < ns.length, !CharacterSet.whitespacesAndNewlines.contains(ns.character(at: i).scalar) { i += 1 }
                       while i < ns.length, CharacterSet.whitespacesAndNewlines.contains(ns.character(at: i).scalar) { i += 1 } }
            else { i = max(0, i - 1)
                   while i > 0, CharacterSet.whitespacesAndNewlines.contains(ns.character(at: i).scalar) { i -= 1 }
                   while i > 0, !CharacterSet.whitespacesAndNewlines.contains(ns.character(at: i - 1).scalar) { i -= 1 } }
            return i
        }
        var a = r.location, b = r.location + r.length
        if start != 0 { a = step(a, start) }
        if end != 0 {   // end: move to the end of the next/previous word
            if end > 0 { b = step(b, 1); while b < ns.length, !CharacterSet.whitespacesAndNewlines.contains(ns.character(at: b).scalar) { b += 1 } }
            else { b = step(b, -1); while b > 0, CharacterSet.whitespacesAndNewlines.contains(ns.character(at: b - 1).scalar) { b -= 1 }
                   if b <= a { return } }
        }
        guard b > a else { return }
        r = NSRange(location: a, length: b - a)
        sideText.setSelectedRange(r); sideText.scrollRangeToVisible(r); selectionMade(r)
    }
    var previewEnd: Any?
    func previewSelection() {
        let r = sideText.selectedRange()
        guard r.length > 0, let a = filmTimeAt(r.location), let b = filmTimeAt(r.location + r.length),
              let p = player.player else { return }
        if let o = previewEnd { p.removeTimeObserver(o); previewEnd = nil }
        let local = filmMode || playlistMode ? 0 : clipT0
        p.seek(to: CMTime(seconds: max(0, a - local - 0.05), preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        p.play()
        previewEnd = p.addBoundaryTimeObserver(forTimes: [NSValue(time: CMTime(seconds: b - local + 0.25, preferredTimescale: 600))], queue: .main) { [weak self] in
            p.pause(); if let o = self?.previewEnd { p.removeTimeObserver(o); self?.previewEnd = nil }
        }
    }
    /// One button: the transcript's file path on this Mac, then the full transcript, to the clipboard.
    /// The file is the merlib-dump source transcript when the person has one, else a copy Mirror keeps.
    @objc func copyTranscript() {
        guard !filmLines.isEmpty else { mic.stringValue = "No transcript loaded"; setPlaceholder(mic.stringValue); return }
        let text = sideText.string
        let parts = filmKey.split(separator: "/", maxSplits: 1).map(String.init)
        let work = (parts.last ?? filmKey).replacingOccurrences(of: "ep:", with: "")
        let safe = work.replacingOccurrences(of: "/", with: "-")
        let fm = FileManager.default, home = fm.homeDirectoryForCurrentUser
        var url: URL? = nil
        if parts.count == 2 {
            let m = home.appendingPathComponent("work/merlib-dump/sources/\(parts[0].split(separator: "-").last ?? "")/video/\(safe).txt")
            if fm.fileExists(atPath: m.path) { url = m }
        }
        if url == nil {
            let dir = home.appendingPathComponent("Library/Application Support/Mirror/transcripts")
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let f = dir.appendingPathComponent("\(safe).txt")
            try? (title.stringValue + "\n\n" + text + "\n").write(to: f, atomically: true, encoding: .utf8)
            url = f
        }
        let pb = NSPasteboard.general; pb.clearContents()
        pb.setString((url?.path ?? "") + "\n\n" + text, forType: .string)
        mic.stringValue = "Copied: path + full transcript (\(text.split(separator: " ").count) words)"; setPlaceholder(mic.stringValue)
    }
    func playFromChar(_ c: Int) {
        guard let t = filmTimeAt(c) else { return }
        if playlistMode || filmMode {
            player.player?.seek(to: CMTime(seconds: max(0, t - 0.05), preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
            player.player?.play()
        } else { expectAnswer = true; call("/goto?t=\(t)") }
    }
    func selectionMade(_ r: NSRange) {
        guard r.length > 0, let a = filmTimeAt(r.location), let b = filmTimeAt(r.location + r.length) else { return }
        let n = (sideText.string as NSString).substring(with: r).split(whereSeparator: { $0 == " " || $0 == "\n" }).count
        mic.stringValue = String(format: "Selected %d words (%d:%02d–%d:%02d) — ⌥S keeps it as an answer", n,
                                 Int(a) / 60, Int(a) % 60, Int(b) / 60, Int(b) % 60)
        setPlaceholder(mic.stringValue)
    }
    /// You are working in the sidebar (pointer over it with text selected): don't scroll under you.
    var userInSidebar: Bool {
        guard sideText.selectedRange().length > 0, let w = side.window else { return false }
        let r = w.convertToScreen(side.convert(side.bounds, to: nil))
        return r.contains(NSEvent.mouseLocation)
    }
    /// Film time at a character of the sidebar text: its line's t0 + its share of the line.
    func filmTimeAt(_ c: Int) -> Double? {
        guard let i = lineRanges.lastIndex(where: { $0.location <= c }) else { return nil }
        let r = lineRanges[i], l = filmLines[i]
        let off = max(0, min(r.length, c - r.location))
        if !l.3.isEmpty {   // the word under the character → its own start time
            let before = (l.2 as NSString).substring(to: off)
            let j = before.filter { $0 == " " }.count
            if j < l.3.count { return l.3[j] }
            return l.1
        }
        return l.0 + Double(off) / Double(max(1, r.length)) * (l.1 - l.0)
    }
    /// The text selected in the sidebar → a hand-picked answer for this guest + film (host /pick).
    /// Text in the ask box at that moment is kept as the question it answers.
    @discardableResult func keepSelectionAsAnswer() -> Bool {
        let sel = sideText.selectedRange()
        guard sel.length > 0, filmKey.contains("/"), let t0 = filmTimeAt(sel.location),
              let t1 = filmTimeAt(sel.location + sel.length) else { return false }
        let text = ((sideText.string as NSString).substring(with: sel))
            .components(separatedBy: .newlines).map { $0.replacingOccurrences(of: #"^\d+:\d\d\s+"#, with: "", options: .regularExpression) }
            .joined(separator: " ").trimmingCharacters(in: .whitespaces)
        let parts = filmKey.split(separator: "/", maxSplits: 1).map(String.init)
        var c = URLComponents(string: base + "/pick")!
        c.queryItems = [.init(name: "guest", value: parts[0]), .init(name: "work", value: parts[1]),
                        .init(name: "t0", value: String(max(0, t0 - 0.2))), .init(name: "t1", value: String(t1 + 0.3)),
                        .init(name: "text", value: text), .init(name: "label", value: ask.stringValue)]
        URLSession.shared.dataTask(with: c.url!).resume()
        mic.stringValue = "Kept as an answer: “\(text.prefix(60))…”"; setPlaceholder(mic.stringValue)
        sideText.setSelectedRange(NSRange(location: sel.location, length: 0))
        return true
    }
    // ── karaoke: light the word being spoken (time ESTIMATED by character share — no word stamps) ──
    var prefix = "", words: [String] = [], clipCut = true, clipT0 = 0.0, clipT1 = 0.0
    var wordTimes: [(Double, Double)] = []
    var verified = false
    var tick: Any?
    var lastLit = -2
    lazy var continuous = UserDefaults.standard.bool(forKey: "editorMode")    // an answer keeps playing on through the same film until you ask again         // at the end of a clip, carry on into the next part of the film
    func startKaraoke() {
        guard tick == nil, let p = player.player else { return }
        tick = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.12, preferredTimescale: 600), queue: .main) { [weak self] t in
            self?.follow(t.seconds)
        }
        NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] n in
            guard let self, (n.object as? AVPlayerItem) === self.player.player?.currentItem, self.continuous else { return }
            _ = n   // the queue carries on by itself; nothing to ask the host
        }
    }
    func follow(_ t: Double) {
        guard let item = player.player?.currentItem else { return }
        let fmt = { (x: Double) -> String in x.isFinite && x >= 0 ? String(format: "%d:%02d", Int(x) / 60, Int(x) % 60) : "–" }
        clock.stringValue = "\(fmt(t)) / \(fmt(item.duration.seconds))"
        playB.image = NSImage(systemSymbolName: (player.player?.rate ?? 0) > 0 ? "pause.fill" : "play.fill", accessibilityDescription: nil)
        paintLines(filmTime(t)); savePlace(filmTime(t))
        var t = t
        if filmMode {
            // One long film: the words on screen are those of the clip-span the playhead is in.
            let k = parts.lastIndex(where: { ($0["t0"] as? Double ?? 0) <= t + 0.05 }) ?? 0
            if k != currentPart || (words.isEmpty && t >= clipT0 && t <= clipT1) { setPart(k) }
            if t > clipT1 + 1.5 { if lastLit != -1 || !words.isEmpty { words = []; wordTimes = []; caption.attributedStringValue = NSAttributedString(string: prefix, attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.5), .font: NSFont.systemFont(ofSize: 11, weight: .medium)]); lastLit = -1 }; return }
            t -= clipT0
            if wordTimes.count != words.count {      // estimate across the clip's own span
                let f = t / max(0.1, clipT1 - clipT0), total = Double(words.reduce(0) { $0 + $1.count + 1 })
                var acc = 0.0, lit = words.count - 1
                for (k, w) in words.enumerated() { let nx = acc + Double(w.count + 1); if f * total < nx { lit = k; break }; acc = nx }
                if f < 0 { lit = -1 }
                if lit != lastLit { paint(lit) }
                return
            }
        } else if let k = items.firstIndex(where: { $0 === item }), k != currentPart { setPart(k) }   // queue moved on
        guard !words.isEmpty else { return }
        if (clipCut || filmMode) && wordTimes.count == words.count {          // exact
            var lit = -1
            for (k, w) in wordTimes.enumerated() where t >= w.0 - 0.05 { lit = k }
            if lit != lastLit { paint(lit) }
            return
        }
        let (a, b) = clipCut ? (0.0, item.duration.seconds.isFinite ? item.duration.seconds : 0) : (clipT0, clipT1)
        guard b > a else { return }
        let f = (t - a) / (b - a)
        let total = Double(words.reduce(0) { $0 + $1.count + 1 })
        var acc = 0.0, lit = words.count - 1
        for (k, w) in words.enumerated() {
            let next = acc + Double(w.count + 1)
            if f * total < next { lit = k; break }
            acc = next
        }
        if f < 0 { lit = -1 }
        if lit != lastLit { paint(lit) }
    }
    // ── sentences + reels ──
    var markedIn: Int?
    var inFilm: Bool { prefix.contains("film part") }
    /// Word range of the sentence containing word k (sentence ends at . ? !).
    func sentence(at k: Int) -> (Int, Int) {
        guard !words.isEmpty else { return (0, 0) }
        let k = max(0, min(k, words.count - 1))
        var a = k; while a > 0, !Self.ends(words[a - 1]) { a -= 1 }
        var b = k; while b < words.count - 1, !Self.ends(words[b]) { b += 1 }
        return (a, b)
    }
    static func ends(_ w: String) -> Bool { w.hasSuffix(".") || w.hasSuffix("?") || w.hasSuffix("!") }
    func reel(_ w0: Int, _ w1: Int) {
        let (a, b) = (min(w0, w1), max(w0, w1))
        mic.stringValue = "Saving reel: “\(words[a...b].joined(separator: " "))”…"
        guard let u = URL(string: base + "/reel?w0=\(a)&w1=\(b)") else { return }
        URLSession.shared.dataTask(with: u) { [weak self] d, _, _ in
            let r = d.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            DispatchQueue.main.async {
                if let t = r?["text"] as? String { self?.mic.stringValue = "Reel saved — “\(t)”" }
                else { self?.mic.stringValue = "Reel not saved: \(r?["error"] as? String ?? "host unreachable")" }
            }
        }.resume()
    }
    // Hold-Space extraction
    var holdFrom: Int?
    func holdStart() { holdFrom = max(0, lastLit) }
    func holdCancel() { holdFrom = nil }
    func holdEnd() {
        guard let a = holdFrom else { return }
        holdFrom = nil
        reel(a, max(a, lastLit))
    }
    func scratch(_ sec: Double) {
        guard let p = player.player else { return }
        p.pause()
        p.seek(to: CMTime(seconds: max(0, p.currentTime().seconds + sec), preferredTimescale: 600),
               toleranceBefore: .zero, toleranceAfter: .zero)
        scratchTimer?.invalidate()
        scratchTimer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { _ in p.play() }  // resume when you let go
    }
    var scratchTimer: Timer?
    func reelSentence() { guard lastLit >= 0 else { return }; let (a, b) = sentence(at: lastLit); reel(a, b) }
    func markIn() { markedIn = max(0, lastLit); mic.stringValue = "Reel starts at “\(words.isEmpty ? "" : words[markedIn!])” — ⌥O to end it" }
    func markOut() { guard let i = markedIn else { mic.stringValue = "Press ⌥I first to mark where the reel starts"; return }
                     reel(i, max(0, lastLit)); markedIn = nil }

    func paint(_ lit: Int) {
        lastLit = lit
        let base = NSColor.white
        let s = NSMutableAttributedString(string: prefix, attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.5),
                                                                        .font: NSFont.systemFont(ofSize: 11, weight: .medium)])
        caption.attributedStringValue = filmLines.isEmpty ? s
            : NSAttributedString(string: prefix, attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.5),
                                                              .font: NSFont.systemFont(ofSize: 11, weight: .medium)])
        // The whole transcript in the sidebar; the spoken word lit and kept in view.
        let t = NSMutableAttributedString(), f = NSFont.systemFont(ofSize: 14)
        var litRange = NSRange(location: 0, length: 0)
        let (lo, hiIncl) = sentence(at: max(lit, 0))
        for (k, w) in words.enumerated() {
            let inSentence = k >= lo && k <= hiIncl
            var at: [NSAttributedString.Key: Any] = [.font: k == lit ? NSFont.systemFont(ofSize: 14, weight: .semibold) : f,
                .foregroundColor: k == lit ? base : base.withAlphaComponent(inSentence ? 0.9 : (k < lit ? 0.4 : 0.6))]
            if let h = holdFrom, k >= h, k <= lit { at[.backgroundColor] = NSColor.systemRed.withAlphaComponent(0.55) }
            if k == lit { at[.underlineStyle] = NSUnderlineStyle.thick.rawValue; at[.underlineColor] = NSColor.systemYellow
                          litRange = NSRange(location: t.length, length: (w as NSString).length) }
            t.append(NSAttributedString(string: w + " ", attributes: at))
        }
        guard filmLines.isEmpty else { return }   // the whole film's transcript owns the sidebar
        sideText.textStorage?.setAttributedString(t)
        if lit >= 0 { sideText.scrollRangeToVisible(litRange) }
    }
}

/// The sidebar's text: behaves like the ray-graph editor's transcript.
extension unichar { var scalar: Unicode.Scalar { Unicode.Scalar(self) ?? " " } }

final class WordTextView: NSTextView {
    // the selection keeps its blue even when focus is on the glass
    override var shouldDrawInsertionPoint: Bool { false }
    override func setSelectedRanges(_ r: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        super.setSelectedRanges(r, affinity: affinity, stillSelecting: stillSelecting)
        layoutManager?.removeTemporaryAttribute(.backgroundColor, forCharacterRange: NSRange(location: 0, length: (string as NSString).length))
        if let s = r.first?.rangeValue, s.length > 0 {
            layoutManager?.addTemporaryAttribute(.backgroundColor, value: NSColor.systemBlue.withAlphaComponent(0.55), forCharacterRange: s)
        }
    }
    var onClick: ((Int) -> Void)?
    var onSelect: ((NSRange) -> Void)?
    var anchor: Int?
    func wordRange(at c: Int) -> NSRange {
        let ns = string as NSString
        guard ns.length > 0 else { return NSRange(location: 0, length: 0) }
        return selectionRange(forProposedRange: NSRange(location: min(max(0, c), ns.length - 1), length: 0), granularity: .selectByWord)
    }
    override func mouseDown(with e: NSEvent) {
        let c = characterIndexForInsertion(at: convert(e.locationInWindow, from: nil))
        if e.modifierFlags.contains(.shift), let a = anchor {
            let w0 = wordRange(at: min(a, c)), w1 = wordRange(at: max(a, c) - (c > a ? 1 : 0))
            let r = NSUnionRange(w0, w1)
            setSelectedRange(r); onSelect?(r); return
        }
        anchor = c
        super.mouseDown(with: e)                 // tracks a drag until mouse-up
        let sel = selectedRange()
        if sel.length == 0 { onClick?(c); return }
        // snap the dragged selection to whole words
        let r = NSUnionRange(wordRange(at: sel.location), wordRange(at: sel.location + sel.length - 1))
        setSelectedRange(r); anchor = sel.location; onSelect?(r)
    }
}

/// Click a line in the sidebar transcript → play the film from there (host /goto).
final class LineLinkDelegate: NSObject, NSTextViewDelegate {
    weak var stage: StageLayer?
    init(stage: StageLayer) { self.stage = stage }
    func textView(_ v: NSTextView, menu: NSMenu, for e: NSEvent, at i: Int) -> NSMenu? {
        guard v.selectedRange().length > 0 else { return menu }
        let m = NSMenu(); let it = NSMenuItem(title: "Keep as answer  (⌥S)", action: #selector(keep), keyEquivalent: "")
        it.target = self; m.addItem(it); m.addItem(.separator())
        for x in menu.items { menu.removeItem(x); m.addItem(x) }
        return m
    }
    @objc func keep() { stage?.keepSelectionAsAnswer() }
    func textView(_ v: NSTextView, clickedOnLink link: Any, at i: Int) -> Bool {
        guard let s = link as? String, s.hasPrefix("goto:"), let st = stage,
              let t = st.filmTimeAt(i) ?? Double(s.dropFirst(5)) else { return false }
        if st.playlistMode || st.filmMode {      // the whole film is loaded: just seek it
            st.player.player?.seek(to: CMTime(seconds: max(0, t - 0.05), preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero); st.player.player?.play()   // frame-exact, not the nearest keyframe
        } else { st.expectAnswer = true; st.call("/goto?t=\(t)") }
        return true
    }
}

/// The reply web view: loads once, then ▶ play: links go to the glass instead of navigating.
/// Top-left corner of the answer panel: drag to resize it; the size is remembered.
final class ReplyGrip: NSView {
    weak var stage: StageLayer?
    var start = NSPoint.zero, startSize = NSSize.zero
    init(stage: StageLayer) { self.stage = stage; super.init(frame: .zero); toolTip = "Drag to resize the answer" }
    required init?(coder: NSCoder) { nil }
    override func draw(_ r: NSRect) {
        NSColor.white.withAlphaComponent(0.35).setStroke()
        for i in 0..<3 { let k = CGFloat(4 + i * 4); let p = NSBezierPath()
            p.move(to: NSPoint(x: 3, y: bounds.height - 3 - k)); p.line(to: NSPoint(x: 3 + k, y: bounds.height - 3)); p.stroke() }
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    override func mouseDown(with e: NSEvent) { start = NSEvent.mouseLocation; startSize = stage?.replySize ?? .zero }
    override func mouseDragged(with e: NSEvent) {
        guard let st = stage, let sv = st.replyPanel.superview else { return }
        let p = NSEvent.mouseLocation
        st.replySize = NSSize(width: startSize.width - (p.x - start.x), height: startSize.height + (p.y - start.y))
        st.layoutReply(in: sv.bounds)
    }
    override func mouseUp(with e: NSEvent) {
        guard let st = stage else { return }
        st.replySize = st.replyPanel.frame.size
        UserDefaults.standard.set(st.replySize.width, forKey: "replyW"); UserDefaults.standard.set(st.replySize.height, forKey: "replyH")
    }
}

final class ReplyNav: NSObject, WKNavigationDelegate {
    weak var stage: StageLayer?
    init(stage: StageLayer) { self.stage = stage }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        guard let st = stage else { return }
        st.replyLoaded = true
        if let r = st.pendingReply { st.pendingReply = nil; st.showReply(r, reveal: st.view.isHidden) }   // never over a playing film
    }
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let u = a.request.url else { decisionHandler(.allow); return }
        if u.scheme == "copy" { stage?.copyReply(); decisionHandler(.cancel); return }
        if u.scheme == "hue", let st = stage {          // an offer: re-hue the same lines with that kind of fact
            let f = String(u.absoluteString.dropFirst("hue:".count)); st.hue(st.hueSel, facets: f); decisionHandler(.cancel); return
        }
        if u.scheme == "hue-ask" {
            stage?.hueAsk(String(u.absoluteString.dropFirst("hue-ask:".count))); decisionHandler(.cancel); return
        }
        if u.scheme == "play" {
            let s = u.absoluteString.dropFirst("play:".count)
            let parts = s.split(separator: "@", maxSplits: 1).map(String.init)
            if parts.count == 2, let t = Double(parts[1]) { stage?.playFilm(parts[0], at: t) }
            decisionHandler(.cancel); return
        }
        if u.isFileURL, u.lastPathComponent == "reply.html" { decisionHandler(.allow); return }   // the panel itself
        if u.isFileURL { NSWorkspace.shared.open(u); decisionHandler(.cancel); return }        // a Hue source file opens in its app
        NSWorkspace.shared.open(u); decisionHandler(.cancel)          // other links open in the browser
    }
}

/// Enter in the ask box asks; Esc clears it and hands the keys back to the glass.
final class AskDelegate: NSObject, NSTextFieldDelegate {
    weak var stage: StageLayer?
    init(stage: StageLayer) { self.stage = stage }
    func control(_ c: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
        if sel == #selector(NSResponder.insertNewline(_:)) {
            // Enter with an empty field sends what you SAID (shown in the field); otherwise what you typed.
            if stage?.agentSelection == nil, stage?.ask.stringValue.trimmingCharacters(in: .whitespaces).isEmpty ?? true {
                stage?.fadeOutForAsk(); stage?.expectAnswer = true; stage?.call("/answer"); c.window?.makeFirstResponder(c.window?.contentView)
            } else { stage?.submit() }
            return true
        }
        if sel == #selector(NSResponder.cancelOperation(_:)) {
            stage?.closeVideo(); return true
        }
        return false
    }
}

/// Mirror starts the talk-show host itself if it isn't running, and stops it on quit.
enum HostProcess {
    static var proc: Process?
    static func ensure() {
        guard let u = URL(string: "http://127.0.0.1:8790/state") else { return }
        var r = URLRequest(url: u); r.timeoutInterval = 1.5
        URLSession.shared.dataTask(with: r) { _, resp, _ in
            if resp != nil { return }                    // already running
            let host = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("work/apple/bin/host")
            guard FileManager.default.isExecutableFile(atPath: host.path) else { return }
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            p.arguments = [host.path, "--no-open"]
            var env = ProcessInfo.processInfo.environment
            env["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin"
            p.environment = env
            try? p.run(); proc = p
        }.resume()
    }
    static func stop() { proc?.terminate() }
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
        if view?.frozen == true { return }      // frozen glass = no stream; it restarts on unfreeze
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

    /// The glass froze: stop the stream entirely. restart() brings it back when it goes live.
    @MainActor func pause() {
        let old = stream; stream = nil
        old?.stopCapture { _ in }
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
        view?.show(surf)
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
        window.isMovableByWindowBackground = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.minSize = NSSize(width: 60, height: 40)
        let v = GlassView(frame: NSRect(origin: .zero, size: rect.size))
        v.autoresizingMask = [.width, .height]
        let menu = NSMenu()
        menu.addItem(withTitle: "Flip (Mirror)  F", action: #selector(flip), keyEquivalent: "")
        menu.addItem(withTitle: "Glass Sheen  G", action: #selector(sheen), keyEquivalent: "")
        menu.addItem(withTitle: "Show Saved Clips", action: #selector(clips), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Mirror Help", action: #selector(help), keyEquivalent: "")
        menu.addItem(withTitle: "Quit Mirror", action: #selector(NSApp.terminate(_:)), keyEquivalent: "")
        v.menu = menu
        window.contentView = v
        window.delegate = self
        capture.view = v; capture.window = window
        v.onFrozen = { [weak self] f in if f { self?.capture.pause() } else { self?.capture.restart() } }
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(v)
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.addObserver(forName: .showAppHelp, object: nil, queue: .main) { [weak self] _ in self?.help() }
        Task { await capture.start() }
        HostProcess.ensure()
    }

    func windowDidMove(_ n: Notification) { capture.follow() }
    func windowDidResize(_ n: Notification) { capture.follow() }
    func windowDidChangeScreen(_ n: Notification) { capture.restart() }
    func applicationWillTerminate(_ n: Notification) { HostProcess.stop() }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }

    @objc func flip() { (window.contentView as? GlassView)?.mirrored.toggle() }
    @objc func sheen() { (window.contentView as? GlassView)?.sheen.isHidden.toggle() }
    @objc func clips() {
        if !FileManager.default.fileExists(atPath: GlassView.logURL.path) {
            try? "# Mirror clips\n".write(to: GlassView.logURL, atomically: true, encoding: .utf8) }
        NSWorkspace.shared.open(GlassView.logURL)
    }
    @objc func help() {
        let p = NSPopover()
        p.behavior = .transient
        p.contentViewController = NSHostingController(rootView: AppHelpView(
            appName: "Mirror",
            tagline: "A piece of glass. It shows, live, what is on the screen behind it.",
            usage: [("hand.draw", "Drag the top strip to move; drag an edge to resize"),
                    ("arrow.left.and.right.righttriangle.left.righttriangle.right", "F flips it into a true mirror"),
                    ("sparkles", "G toggles the glass sheen"),
                    ("contextualmenu.and.cursorarrow", "Right-click for the menu"),
                    ("pause.circle", "Pointer on the glass = it holds still; every selection stays highlighted in yellow; R takes a fresh snapshot"),
                    ("play.rectangle", "Talk, or type a question + Enter; Space asks what you said + highlighted. The answer plays ON the glass · ⇧←/⇧→ prev/next answer · ⌥←/⌥→ before/after in the same film (it also carries on by itself) · ←/→ ±5 s · ⌥K play/pause · ⌥V hide video · ⌥X not this film · ⌥S keep this sentence as a Reel · ⌥I/⌥O mark a Reel from…to · ⌥C carry on into the next part · ⌥W whole film · HOLD Space while it plays = extract a Reel · two-finger swipe = scratch · ⌥R fresh snapshot · ⌥F flip · ⌥G sheen"),
                    ("text.cursor", "Drag over text to select: it is copied AND saved automatically (green flash); real text from Terminal/iTerm2"),
                    ("list.bullet.clipboard", "Right-click ▸ Show Saved Clips"),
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
        let editItem = NSMenuItem(); main.addItem(editItem)      // ⌘C / ⌘A reach the answer panel's text selection
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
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
