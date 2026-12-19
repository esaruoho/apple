// BookScan — "show the book to the agent". CLI + window front-end; the scanning itself is
// shared/BookScanEngine.swift (also used by GlassMirror's Scan Book…).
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
let photosDir = popFlag("--photos")   // build a book from photo files already on disk (e.g. imported from the iPhone)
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
// ---- --photos DIR: no camera; every photo in the folder, in shooting order (IMG_ number) ----
if let dir = photosDir {
    let exts: Set<String> = ["heic", "jpg", "jpeg", "png", "tif", "tiff"]
    let files = ((try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? [])
        .filter { exts.contains(($0 as NSString).pathExtension.lowercased()) }
        .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    guard !files.isEmpty else { err("no photos in \(dir)"); exit(2) }
    let e = BookScanEngine(bookName: bookName, outRoot: outRoot)
    for (i, f) in files.enumerated() {
        let u = URL(fileURLWithPath: dir).appendingPathComponent(f)
        guard let cg = BookScanEngine.loadPhoto(u) else { err("  skip (unreadable): \(f)"); continue }
        err("  \(i + 1)/\(files.count)  \(f)")
        e.addStill(cg)
    }
    let n = e.finish()
    err("📕 done — \(n) pages\n   \(e.pdfURL.path)\n   \(e.txtURL.path)")
    exit(0)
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

// ---- the engine (shared/BookScanEngine.swift) -----------------------------------
let engine = BookScanEngine(bookName: bookName, outRoot: outRoot)
engine.steadySecs = steadySecs; engine.sameThresh = sameThresh; engine.steadyMotion = steadyMotion
engine.speak = speak
let bookDir = engine.bookDir, pdfURL = engine.pdfURL, txtURL = engine.txtURL
var onStatus: ((String) -> Void)? = nil      // the preview window's big status line
engine.onStatus = { s, isAnnouncement in
    if let f = onStatus { DispatchQueue.main.async { f(s.trimmingCharacters(in: .whitespacesAndNewlines)) } }
    FileHandle.standardError.write((isAnnouncement ? "\r\u{1B}[2K\(s)\n" : "\r\u{1B}[2K\(s)").data(using: .utf8)!)
}
func announce(_ s: String) { engine.announce(s) }
func say(_ s: String) {
    guard speak else { return }
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/say"); p.arguments = [s]
    try? p.run()
}

// ---- session -----------------------------------------------------------------
func vdim(_ f: AVCaptureDevice.Format) -> Int {
    let d = CMVideoFormatDescriptionGetDimensions(f.formatDescription); return Int(d.width) * Int(d.height)
}
let session = AVCaptureSession()
session.beginConfiguration()
do { session.addInput(try AVCaptureDeviceInput(device: device)) } catch { err("camera input failed: \(error)"); exit(3) }
if !screenMode, let best = device.formats.max(by: { vdim($0) < vdim($1) }), (try? device.lockForConfiguration()) != nil {
    device.activeFormat = best; device.unlockForConfiguration()
}
let out = AVCaptureVideoDataOutput()
out.alwaysDiscardsLateVideoFrames = true
out.setSampleBufferDelegate(engine, queue: DispatchQueue(label: "bookscan.frames"))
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
engine.onQuad = { quad, color in
    DispatchQueue.main.async {
        guard let quad = quad else { quadLayer.path = nil; return }
        let path = CGMutablePath()
        // Vision: normalised, origin bottom-left. Capture-device points: origin top-left.
        // Frames arrive already rotated to how the phone is held, so map Vision's
        // normalised coords (origin bottom-left) into the aspect-fit video rect.
        let b = preview.bounds, fs = engine.frameSize
        let sc = min(b.width / fs.width, b.height / fs.height)
        let vw = fs.width * sc, vh = fs.height * sc
        let vx = b.midX - vw / 2, vy = b.midY - vh / 2
        let flipped = preview.isGeometryFlipped
        let pts = quad.map { CGPoint(x: vx + $0.x * vw, y: flipped ? vy + (1 - $0.y) * vh : vy + $0.y * vh) }
        path.addLines(between: pts); path.closeSubpath()
        quadLayer.path = path; quadLayer.strokeColor = color.cgColor
    }
}
engine.onCapture = { cg, n in
    DispatchQueue.main.async {
        thumb.image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        let a = CABasicAnimation(keyPath: "opacity"); a.fromValue = 0.7; a.toValue = 0; a.duration = 0.35
        flash.add(a, forKey: "flash")
        win.title = "BookScan — \(bookName) — \(n) pages"
    }
}
func handleKey(_ k: String) {
    switch k {
    case "u": engine.undo()
    case "p": engine.togglePause()
    case "q": finish()
    case " ": engine.takeNow()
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
    let n = engine.finish()
    announce("\n📕 done — \(n) pages\n   \(pdfURL.path)\n   \(txtURL.path)")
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
