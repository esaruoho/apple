// BookScan — "show the book to the agent".
// Wave the iPhone (Continuity Camera) at a page; when the page is steady and NEW,
// it is captured, perspective-flattened, OCR'd on the Neural Engine, and appended
// to a searchable PDF that is rewritten after every page. You hear "next" when the
// next page can be shown.
//
// Idea page: wiki/apple-could-do-it/show-the-book.md
// FEATURE-CARD >> bookscan/bookscan.feature
//
// Usage (via bin/bookscan, which execs this in-bundle binary):
//   bookscan [name] [--screen] [--device <substr>] [--steady 0.6] [--same 0.6] [--say] [--list] [--out DIR]
// --screen: record the USB iPhone's SCREEN — open the iPhone Camera app and frame the page there.
// While running, type + Enter:  u = undo last page · p = pause/resume · q = finish

import Foundation
import AVFoundation
import AppKit
import QuartzCore
import CoreImage
import CoreText
import ImageIO
import UniformTypeIdentifiers
import Vision
import CoreMediaIO

// ---- args ------------------------------------------------------------------
var args = Array(CommandLine.arguments.dropFirst())
func popFlag(_ n: String) -> String? {
    guard let i = args.firstIndex(of: n), i + 1 < args.count else { return nil }
    let v = args[i + 1]; args.removeSubrange(i...(i + 1)); return v
}
func popBool(_ n: String) -> Bool { let h = args.contains(n); args.removeAll { $0 == n }; return h }
let listOnly = popBool("--list")
let speak = popBool("--say")
let deviceMatch = popFlag("--device")
let screenMode = popBool("--screen")   // record the wired iPhone's SCREEN (iPhone Camera app) instead of Continuity Camera
let steadySecs = Double(popFlag("--steady") ?? "0.5") ?? 0.5      // how long the page must hold still
let sameThresh = Double(popFlag("--same") ?? "0.5") ?? 0.5
let steadyMotion = Double(popFlag("--motion") ?? "6") ?? 6     // mean thumbnail change below this = still        // word overlap ≥ this = same page
let outRoot = popFlag("--out") ?? (NSHomeDirectory() + "/Documents/BookScan")
let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd-HHmmss"
let bookName = args.first ?? "book-\(fmt.string(from: Date()))"

func err(_ s: String) { FileHandle.standardError.write((s + "\n").data(using: .utf8)!) }

// ---- device ------------------------------------------------------------------
// A USB-wired iPhone/iPad SCREEN is a "muxed" device that macOS hides until this is set.
func allowScreenDevices() {
    var addr = CMIOObjectPropertyAddress(
        mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyAllowScreenCaptureDevices),
        mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
        mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
    var allow: UInt32 = 1
    CMIOObjectSetPropertyData(CMIOObjectID(kCMIOObjectSystemObject), &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &allow)
}
allowScreenDevices()
func screenDevices() -> [AVCaptureDevice] {
    AVCaptureDevice.DiscoverySession(deviceTypes: [.external], mediaType: .muxed, position: .unspecified).devices
}
func cameraDevices() -> [AVCaptureDevice] {
    AVCaptureDevice.DiscoverySession(deviceTypes: [.continuityCamera, .external, .builtInWideAngleCamera],
                                     mediaType: .video, position: .unspecified).devices
}
// The screen device appears a moment after the property is set: wait up to 6 s for it.
func waitForScreen() -> [AVCaptureDevice] {
    for _ in 0..<30 { let d = screenDevices(); if !d.isEmpty { return d }; RunLoop.current.run(until: Date().addingTimeInterval(0.2)) }
    return []
}
if listOnly {
    for d in cameraDevices() { print("• \(d.localizedName)  [\(d.deviceType.rawValue)]") }
    for d in waitForScreen() { print("• \(d.localizedName)  [iPhone/iPad screen — use --screen]") }
    exit(0)
}
func pickDevice() -> AVCaptureDevice? {
    if screenMode {
        let ds = waitForScreen()
        if let m = deviceMatch { return ds.first { $0.localizedName.range(of: m, options: .caseInsensitive) != nil } }
        return ds.first
    }
    let ds = cameraDevices()
    if let m = deviceMatch { return ds.first { $0.localizedName.range(of: m, options: .caseInsensitive) != nil } }
    return ds.first { $0.deviceType == .continuityCamera }
}
guard let device = pickDevice() else {
    if screenMode {
        err("No iPhone screen found. Plug the iPhone in by USB, unlock it, tap Trust, and close any app")
        err("using it (QuickTime, Continuity Camera, GlassMirror — one app at a time). Then open the Camera app.")
    } else {
        err("No Continuity Camera found. Bring the iPhone near (same Apple ID, BT+Wi-Fi on, or USB),")
        err("lock it, keep it still for a moment, or pick another camera: bookscan --list / --device X")
    }
    exit(2)
}

// ---- output ------------------------------------------------------------------
let bookDir = URL(fileURLWithPath: outRoot).appendingPathComponent(bookName)
let pagesDir = bookDir.appendingPathComponent("pages")
try? FileManager.default.createDirectory(at: pagesDir, withIntermediateDirectories: true)
let pdfURL = bookDir.appendingPathComponent("\(bookName).pdf")
let txtURL = bookDir.appendingPathComponent("\(bookName).txt")

// ---- log (so a session that captures nothing can be diagnosed) ----
let logURL = bookDir.appendingPathComponent("bookscan.log")
FileManager.default.createFile(atPath: logURL.path, contents: nil)
let logHandle = try? FileHandle(forWritingTo: logURL)
func logLine(_ s: String) { logHandle?.write((String(format: "%.2f ", Date().timeIntervalSince1970) + s + "\n").data(using: .utf8)!) }

// ---- feedback ----------------------------------------------------------------
func sound(_ name: String) { NSSound(named: NSSound.Name(name))?.play() }
func say(_ s: String) {
    guard speak else { return }
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/say"); p.arguments = [s]
    try? p.run()
}
var lastStatus = ""
var onStatus: ((String) -> Void)? = nil      // the preview window's big status line
func status(_ s: String) {
    guard s != lastStatus else { return }
    lastStatus = s
    if let f = onStatus { DispatchQueue.main.async { f(s) } }
    FileHandle.standardError.write("\r\u{1B}[2K\(s)".data(using: .utf8)!)
}
func announce(_ s: String) { if let f = onStatus { DispatchQueue.main.async { f(s.trimmingCharacters(in: .whitespacesAndNewlines)) } }; FileHandle.standardError.write("\r\u{1B}[2K\(s)\n".data(using: .utf8)!); lastStatus = "" }

// ---- pages -------------------------------------------------------------------
struct Line: Codable { let text: String; let x, y, w, h: Double }   // normalised, origin bottom-left
struct Page { let jpg: URL; let width: Int; let height: Int; var lines: [Line] }
var pages: [Page] = []
let pagesLock = NSLock()

func words(_ s: String) -> Set<String> {
    Set(s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count > 2 })
}
func overlap(_ a: Set<String>, _ b: Set<String>) -> Double {
    if a.isEmpty || b.isEmpty { return 0 }
    return Double(a.intersection(b).count) / Double(min(a.count, b.count))
}

// The phone is usually held in portrait while the frames arrive landscape, so the
// page comes out sideways. Vertical text lines (boxes taller than wide) → try both
// 90° turns and keep the one the fast OCR reads best. Returns the upright image
// plus its fast-OCR lines (reused for the duplicate check).
let rotCtx = CIContext()
func rotated(_ cg: CGImage, _ o: CGImagePropertyOrientation) -> CGImage {
    let im = CIImage(cgImage: cg).oriented(o)
    return rotCtx.createCGImage(im, from: im.extent) ?? cg
}
func readScore(_ ls: [Line]) -> Int { ls.reduce(0) { $0 + $1.text.filter(\.isLetter).count } }
func upright(_ cg: CGImage) -> (CGImage, [Line]) {
    let first = ocr(cg, fast: true)
    let tall = first.filter { $0.h * Double(cg.height) > $0.w * Double(cg.width) }.count
    if first.count >= 3 && tall * 2 < first.count { return (cg, first) }   // already horizontal
    var best = (cg, first, readScore(first))
    for o in [CGImagePropertyOrientation.right, .left, .down] {
        let r = rotated(cg, o); let ls = ocr(r, fast: true); let sc = readScore(ls)
        if sc > best.2 { best = (r, ls, sc) }
    }
    return (best.0, best.1)
}

func ocr(_ cg: CGImage, fast: Bool) -> [Line] {
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = fast ? .fast : .accurate
    req.usesLanguageCorrection = !fast
    try? VNImageRequestHandler(cgImage: cg).perform([req])
    return (req.results ?? []).compactMap { o in
        guard let t = o.topCandidates(1).first?.string else { return nil }
        let b = o.boundingBox
        return Line(text: t, x: b.minX, y: b.minY, w: b.width, h: b.height)
    }
}

// Rewrites the whole PDF: page JPEGs pass through un-recompressed (DCT passthrough),
// with an invisible text layer so the PDF is searchable/selectable.
func writePDF() {
    pagesLock.lock(); let snap = pages; pagesLock.unlock()
    let tmp = pdfURL.deletingLastPathComponent().appendingPathComponent(".\(bookName).pdf.tmp")
    guard let ctx = CGContext(tmp as CFURL, mediaBox: nil, nil) else { return }
    for p in snap {
        // 150 dpi-ish page size: points = pixels * 72/150
        let scale = 72.0 / 150.0
        var box = CGRect(x: 0, y: 0, width: Double(p.width) * scale, height: Double(p.height) * scale)
        ctx.beginPage(mediaBox: &box)
        if let prov = CGDataProvider(url: p.jpg as CFURL),
           let img = CGImage(jpegDataProviderSource: prov, decode: nil, shouldInterpolate: true, intent: .defaultIntent) {
            ctx.draw(img, in: box)
        }
        ctx.setTextDrawingMode(.invisible)
        for l in p.lines {
            let r = CGRect(x: l.x * box.width, y: l.y * box.height, width: l.w * box.width, height: l.h * box.height)
            let font = CTFontCreateWithName("Helvetica" as CFString, max(r.height * 0.8, 1), nil)
            let attr = NSAttributedString(string: l.text, attributes: [.font: font])
            let line = CTLineCreateWithAttributedString(attr)
            let natural = CTLineGetTypographicBounds(line, nil, nil, nil)
            ctx.saveGState()
            ctx.textPosition = .zero
            ctx.translateBy(x: r.minX, y: r.minY + r.height * 0.15)
            if natural > 0 { ctx.scaleBy(x: r.width / natural, y: 1) }   // stretch to the box so selection lines up
            CTLineDraw(line, ctx)
            ctx.restoreGState()
        }
        ctx.endPage()
    }
    ctx.closePDF()
    try? FileManager.default.removeItem(at: pdfURL)
    try? FileManager.default.moveItem(at: tmp, to: pdfURL)
    let text = snap.enumerated().map { "=== page \($0.offset + 1) ===\n" + $0.element.lines.map(\.text).joined(separator: "\n") }
    try? text.joined(separator: "\n\n").write(to: txtURL, atomically: true, encoding: .utf8)
}

// ---- the watcher ---------------------------------------------------------------
final class Watcher: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let ci = CIContext()
    var busy = false
    var paused = false
    var lastQuad: [CGPoint]? = nil
    var steadySince: Date? = nil
    var recentWords: [Set<String>] = []   // last 3 captured pages (duplicate guard)
    var cooldownUntil = Date.distantPast
    var frameN = 0
    var recentQuick: [Set<String>] = []
    // One shot per page: after a capture we are DISARMED until the page changes —
    // it leaves the view, moves a lot, or its text differs. Holding still never re-shoots.
    var armed = true
    var capturedQuad: [CGPoint]? = nil
    var lostSince: Date? = nil
    var lastCompare = Date.distantPast
    var forceNext = false
    var onQuad: (([CGPoint]?, NSColor) -> Void)? = nil
    var frameSize = CGSize(width: 16, height: 9)   // size of the (already rotated) analysed frame
    var onCapture: ((CGImage, Int) -> Void)? = nil

    // Whole-picture motion: mean brightness change of a 48×36 thumbnail between
    // analysed frames (0…255). Measures "is the phone still?" without depending on
    // a page outline, which jitters even when the hand is fine.
    var prevThumb: [UInt8]? = nil
    func motion(_ img: CIImage) -> Double {
        let w = 48, h = 36
        let sx = CGFloat(w) / img.extent.width, sy = CGFloat(h) / img.extent.height
        let small = img.transformed(by: CGAffineTransform(scaleX: sx, y: sy))
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        ci.render(small, toBitmap: &buf, rowBytes: w * 4,
                  bounds: CGRect(x: small.extent.minX, y: small.extent.minY, width: CGFloat(w), height: CGFloat(h)),
                  format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        let g = stride(from: 0, to: buf.count, by: 4).map { buf[$0 + 1] }
        defer { prevThumb = g }
        guard let p = prevThumb, p.count == g.count else { return 255 }
        return Double(zip(p, g).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }) / Double(g.count)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sb: CMSampleBuffer, from c: AVCaptureConnection) {
        frameN += 1
        if busy || paused || frameN % 3 != 0 { return }      // ~10 fps of analysis is plenty
        guard let pb = CMSampleBufferGetImageBuffer(sb) else { return }
        busy = true; defer { busy = false }
        let frame = CIImage(cvPixelBuffer: pb)
        frameSize = frame.extent.size
        let mo = motion(frame)

        // Page outline is OPTIONAL: used to crop when found, otherwise the whole frame is used.
        let seg = VNDetectDocumentSegmentationRequest()
        try? VNImageRequestHandler(ciImage: frame).perform([seg])
        var quad: [CGPoint]? = nil
        if let q = seg.results?.first, q.confidence > 0.5 {
            let qd = [q.topLeft, q.topRight, q.bottomRight, q.bottomLeft]
            if polygonArea(qd) >= 0.12 { quad = qd }
        }

        // Re-arm after a capture once the page clearly changes: big motion (page turning / phone moved).
        if !armed && mo > 25 { armed = true; recentQuick = [] }

        let still = mo < steadyMotion
        if still { if steadySince == nil { steadySince = Date() } } else { steadySince = nil }
        let held = steadySince.map { Date().timeIntervalSince($0) } ?? 0
        logLine(String(format: "motion=%.1f still=%@ held=%.2f quad=%@ armed=%@", mo, still ? "y" : "n", held, quad == nil ? "none" : "yes", armed ? "y" : "n"))

        if !armed && !forceNext {
            onQuad?(quad, .systemGreen)
            status("✅ Page \(pagesCount()) saved — turn the page")
            // Turned the page in place with little motion? Compare text at most once a second.
            guard still, Date().timeIntervalSince(lastCompare) > 1.0 else { return }
            lastCompare = Date()
        } else if !forceNext {
            if held < steadySecs { onQuad?(quad, .systemYellow); status(quad == nil ? "📖 Hold the phone over the page…" : "✋ Hold still…"); return }
        }
        if Date() < cooldownUntil { return }

        // Steady. Crop to the page if we have an outline, else keep the whole picture.
        var img = frame
        if let q = quad {
            let ext = frame.extent
            func px(_ p: CGPoint) -> CIVector { CIVector(x: p.x * ext.width, y: p.y * ext.height) }
            img = frame.applyingFilter("CIPerspectiveCorrection", parameters: [
                "inputTopLeft": px(q[0]), "inputTopRight": px(q[1]),
                "inputBottomRight": px(q[2]), "inputBottomLeft": px(q[3])])
        }
        guard let raw = ci.createCGImage(img, from: img.extent) else { return }
        let (cg, quickLines) = upright(raw)
        let quick = words(quickLines.map(\.text).joined(separator: " "))
        logLine("candidate: \(quick.count) words")
        if quick.count < 8 && !forceNext { status("🔍 I don't see text yet — closer or more light"); return }
        let ov = recentWords.map { overlap(quick, $0) }.max() ?? 0
        if ov >= sameThresh && !forceNext {
            armed = false
            status("✅ Page \(pagesCount()) saved — turn the page")
            return
        }
        forceNext = false
        capturedQuad = quad
        onQuad?(quad, .systemGreen)
        capture(cg, quickWords: quick)
    }

    func capture(_ cg: CGImage, quickWords: Set<String>) {
        let n = pagesCount() + 1
        let url = pagesDir.appendingPathComponent(String(format: "%04d.jpg", n))
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, cg, [kCGImageDestinationLossyCompressionQuality as String: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return }
        recentWords.append(quickWords); if recentWords.count > 3 { recentWords.removeFirst() }
        cooldownUntil = Date().addingTimeInterval(1.0)
        steadySince = nil
        armed = false
        onCapture?(cg, n)
        sound("Tink")
        announce("📸 page \(n) captured (\(cg.width)×\(cg.height)) — next page!")
        say("next")
        pagesLock.lock(); pages.append(Page(jpg: url, width: cg.width, height: cg.height, lines: [])); pagesLock.unlock()
        // Accurate OCR + PDF rewrite off the camera path.
        ocrQueue.async {
            let lines = ocr(cg, fast: false)
            pagesLock.lock()
            if let i = pages.firstIndex(where: { $0.jpg == url }) { pages[i].lines = lines }
            pagesLock.unlock()
            writePDF()
        }
    }

    func undo() {
        pagesLock.lock()
        guard let last = pages.popLast() else { pagesLock.unlock(); announce("nothing to undo"); return }
        pagesLock.unlock()
        try? FileManager.default.removeItem(at: last.jpg)
        if !recentWords.isEmpty { recentWords.removeLast() }
        armed = true
        ocrQueue.async { writePDF() }
        sound("Funk"); announce("↩️  removed page \(pagesCount() + 1) — show it again")
    }
}
let ocrQueue = DispatchQueue(label: "bookscan.ocr")
func pagesCount() -> Int { pagesLock.lock(); defer { pagesLock.unlock() }; return pages.count }
func polygonArea(_ p: [CGPoint]) -> Double {
    var a = 0.0
    for i in 0..<p.count { let j = (i + 1) % p.count; a += p[i].x * p[j].y - p[j].x * p[i].y }
    return abs(a) / 2
}

// ---- session -----------------------------------------------------------------
func vdim(_ f: AVCaptureDevice.Format) -> Int {
    let d = CMVideoFormatDescriptionGetDimensions(f.formatDescription); return Int(d.width) * Int(d.height)
}
let session = AVCaptureSession()
let watcher = Watcher()
session.beginConfiguration()
do { session.addInput(try AVCaptureDeviceInput(device: device)) } catch { err("camera input failed: \(error)"); exit(3) }
if !screenMode, let best = device.formats.max(by: { vdim($0) < vdim($1) }), (try? device.lockForConfiguration()) != nil {
    device.activeFormat = best; device.unlockForConfiguration()
}
let out = AVCaptureVideoDataOutput()
out.alwaysDiscardsLateVideoFrames = true
out.setSampleBufferDelegate(watcher, queue: DispatchQueue(label: "bookscan.frames"))
session.addOutput(out)
session.commitConfiguration()
let dims = CMVideoFormatDescriptionGetDimensions(device.activeFormat.formatDescription)
err("📚 BookScan — \(device.localizedName) at \(dims.width)×\(dims.height)")
err("   saving to \(bookDir.path)")
err("   show a page, hold it steady; you'll hear a tink + 'next'.  Type u⏎ undo · p⏎ pause · q⏎ finish\n")
// ---- preview window ------------------------------------------------------------
final class KeyView: NSView {
    var onKey: ((String) -> Void)?
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with e: NSEvent) {
        if e.keyCode == 53 { onKey?("q"); return }                 // Esc
        onKey?(e.charactersIgnoringModifiers?.lowercased() ?? "")
    }
}
final class WinDelegate: NSObject, NSWindowDelegate {
    func windowWillClose(_ n: Notification) { DispatchQueue.main.async { finish() } }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 960, height: 760),
                   styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
win.isReleasedWhenClosed = false
win.title = "BookScan — \(bookName)"
let winDelegate = WinDelegate(); win.delegate = winDelegate
let root = KeyView(frame: win.contentRect(forFrameRect: win.frame)); root.wantsLayer = true
root.layer?.backgroundColor = NSColor.black.cgColor
win.contentView = root

let barH: CGFloat = 150
let previewHost = NSView(frame: NSRect(x: 0, y: barH, width: root.bounds.width, height: root.bounds.height - barH))
previewHost.autoresizingMask = [.width, .height]; previewHost.wantsLayer = true
root.addSubview(previewHost)
let preview = AVCaptureVideoPreviewLayer(session: session)
preview.videoGravity = .resizeAspect
preview.frame = previewHost.bounds; preview.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
previewHost.layer?.addSublayer(preview)
let quadLayer = CAShapeLayer(); quadLayer.fillColor = nil; quadLayer.lineWidth = 5
preview.addSublayer(quadLayer)
let flash = CALayer(); flash.backgroundColor = NSColor.white.cgColor; flash.opacity = 0
flash.frame = previewHost.bounds; flash.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
previewHost.layer?.addSublayer(flash)

let statusLabel = NSTextField(labelWithString: "Starting camera…")
statusLabel.font = .systemFont(ofSize: 30, weight: .semibold); statusLabel.textColor = .white
statusLabel.frame = NSRect(x: 20, y: 70, width: root.bounds.width - 200, height: 44)
statusLabel.autoresizingMask = [.width]
let hintLabel = NSTextField(labelWithString: "space = take it now   ·   U = undo last   ·   P = pause   ·   Esc = finish")
hintLabel.font = .systemFont(ofSize: 15); hintLabel.textColor = .lightGray
hintLabel.frame = NSRect(x: 20, y: 30, width: root.bounds.width - 200, height: 24); hintLabel.autoresizingMask = [.width]
let thumb = NSImageView(frame: NSRect(x: root.bounds.width - 170, y: 10, width: 160, height: barH - 20))
thumb.imageScaling = .scaleProportionallyUpOrDown; thumb.autoresizingMask = [.minXMargin]
thumb.wantsLayer = true; thumb.layer?.borderColor = NSColor.darkGray.cgColor; thumb.layer?.borderWidth = 1
for v in [statusLabel, hintLabel, thumb] as [NSView] { root.addSubview(v) }

onStatus = { s in statusLabel.stringValue = s }
watcher.onQuad = { quad, color in
    DispatchQueue.main.async {
        guard let quad = quad else { quadLayer.path = nil; return }
        let path = CGMutablePath()
        // Vision: normalised, origin bottom-left. Capture-device points: origin top-left.
        // Frames arrive already rotated to how the phone is held, so map Vision's
        // normalised coords (origin bottom-left) into the aspect-fit video rect.
        let b = preview.bounds, fs = watcher.frameSize
        let sc = min(b.width / fs.width, b.height / fs.height)
        let vw = fs.width * sc, vh = fs.height * sc
        let vx = b.midX - vw / 2, vy = b.midY - vh / 2
        let flipped = preview.isGeometryFlipped
        let pts = quad.map { CGPoint(x: vx + $0.x * vw, y: flipped ? vy + (1 - $0.y) * vh : vy + $0.y * vh) }
        path.addLines(between: pts); path.closeSubpath()
        quadLayer.path = path; quadLayer.strokeColor = color.cgColor
    }
}
watcher.onCapture = { cg, n in
    DispatchQueue.main.async {
        thumb.image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        let a = CABasicAnimation(keyPath: "opacity"); a.fromValue = 0.7; a.toValue = 0; a.duration = 0.35
        flash.add(a, forKey: "flash")
        win.title = "BookScan — \(bookName) — \(n) pages"
    }
}
func handleKey(_ k: String) {
    switch k {
    case "u": watcher.undo()
    case "p": watcher.paused.toggle(); announce(watcher.paused ? "⏸  Paused — press P to resume" : "▶️  Resumed")
    case "q": finish()
    case " ": watcher.forceNext = true; announce("📸 Taking it now…")
    default: break
    }
}
root.onKey = handleKey
win.center(); win.makeKeyAndOrderFront(nil); win.makeFirstResponder(root)
app.activate(ignoringOtherApps: true)

// ---- follow the phone's orientation ----------------------------------------------
// RotationCoordinator reports how the iPhone is held (gravity). Rotate the preview
// AND the analysed/captured frames to match, and reshape the window to portrait.
let rotator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: preview)
var currentAngle: CGFloat = -1
func applyRotation() {
    let a = rotator.videoRotationAngleForHorizonLevelCapture
    guard a != currentAngle else { return }
    currentAngle = a
    if let c = preview.connection, c.isVideoRotationAngleSupported(a) { c.videoRotationAngle = a }
    if let c = out.connection(with: .video), c.isVideoRotationAngleSupported(a) { c.videoRotationAngle = a }
    let portrait = Int(a) % 180 != 0
    let vis = (win.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    let h = min(vis.height - 20, 1000)
    let w: CGFloat = portrait ? max(560, (h - barH) * 3 / 4) : min(vis.width - 40, 1100)
    var f = win.frame; f.size = win.frameRect(forContentRect: NSRect(x: 0, y: 0, width: w, height: portrait ? h - 30 : 760)).size
    f.origin.x = vis.midX - f.width / 2; f.origin.y = vis.maxY - f.height
    win.setFrame(f, display: true, animate: true)
    announce(portrait ? "📱 Portrait — show me a page" : "📱 Landscape — show me a page")
}
applyRotation()
Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in applyRotation() }

session.startRunning()
say("ready")

func finish() -> Never {
    session.stopRunning()
    ocrQueue.sync { writePDF() }
    announce("\n📕 done — \(pagesCount()) pages\n   \(pdfURL.path)\n   \(txtURL.path)")
    exit(0)
}
signal(SIGINT, SIG_IGN)
let sigint = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
sigint.setEventHandler { finish() }
sigint.resume()

DispatchQueue.global().async {
    while let line = readLine() {
        switch line.trimmingCharacters(in: .whitespaces).lowercased() {
        case "u", "p", "q": let k = String(line.trimmingCharacters(in: .whitespaces).lowercased()); DispatchQueue.main.async { handleKey(k) }
        default: break
        }
    }
}
app.run()
