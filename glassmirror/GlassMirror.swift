// GlassMirror.app — a mirror, and nothing else. The front camera fills the window, flipped
// like a real mirror, inside a Liquid Glass frame (macOS 26; blur material on older macOS).
// Drag anywhere to move, resize from the edges. Right-click ▸ Scan Book runs the shared
// BookScanEngine (shared/BookScanEngine.swift) on the frames the mirror already shows. ⌘? = Help. Report card: glassmirror.feature
import SwiftUI
import AVFoundation

import CoreMediaIO

/// Every video source the Mac can see: webcam, USB camera, Continuity Camera iPhone, and a
/// USB-wired iPhone/iPad screen (hidden until kCMIOHardwarePropertyAllowScreenCaptureDevices is set).
final class Camera: ObservableObject {
    let session = AVCaptureSession()
    @Published var devices: [AVCaptureDevice] = []
    @Published var currentID: String?
    @Published var flipped = true          // per device: only the built-in webcam starts flipped
    @Published var rotation = 0            // per device, degrees 0/90/180/270, remembered
    @Published var fit = false             // show the whole picture instead of filling the glass
    private let q = DispatchQueue(label: "glassmirror.camera")

    // ---- Scan Book (shared/BookScanEngine.swift — the same engine bin/bookscan uses) ----
    @Published var scanning = false
    @Published var scanStatus = ""
    @Published var scanPages = 0
    @Published var cropChrome = true          // cut the iPhone Camera app's buttons off a phone-screen feed
    @Published var isScreenDevice = false
    private let videoOut = AVCaptureVideoDataOutput()
    private let frameQ = DispatchQueue(label: "glassmirror.scan")
    private var engine: BookScanEngine?
    /// iPhone Camera app (portrait): top bar ≈ top 12 %, shutter + mode strip ≈ bottom 25 %.
    /// Fixed geometry, never brightness (a page can itself be dark). Normalised, origin bottom-left.
    static let cameraAppViewfinder = CGRect(x: 0, y: 0.25, width: 1, height: 0.63)

    // Photo mode (iPhone screen is the source): the screen is only the VIEWFINDER. You press the
    // iPhone's shutter; bin/iphone-import --watch pulls the full-quality original over USB
    // (ImageCaptureCore) and it goes to engine.addStill. Screen pixels are never scanned —
    // they carry the Camera app's grid/buttons and are ~1000 px (analysis/bookscan-screen-capture-junk-2026-12-19.md).
    private var importer: Process?
    private var photoMode = false
    /// Every photo taken on the phone since this moment goes into the book — so a photo shot
    /// while the importer was reconnecting is never skipped. GLASSMIRROR_SINCE=<epoch> backfills.
    private var photosSince: Double?
    private var usedPhotos = Set<String>()   // names already in the book (importer restarts re-offer them)
    private let importDir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("glassmirror-import")

    private func runImporter() {
        guard scanning, photoMode else { return }
        try? FileManager.default.createDirectory(at: importDir, withIntermediateDirectories: true)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: NSHomeDirectory() + "/work/apple/bin/iphone-import")
        if photosSince == nil {
            photosSince = ProcessInfo.processInfo.environment["GLASSMIRROR_SINCE"].flatMap(Double.init)
                ?? Date().timeIntervalSince1970
        }
        p.arguments = ["--watch", "--since", String(photosSince!), importDir.path]
        let out = Pipe(); p.standardOutput = out; p.standardError = FileHandle.nullDevice
        // iphone-import --watch stays running and prints one path per photo as it lands,
        // so read stdout LINE BY LINE as it arrives (reading only at exit never fired:
        // the photo was downloaded but never reached the book — 2026-12-19).
        var pending = ""
        let lineQueue = DispatchQueue(label: "glassmirror.import")
        let handle: (String) -> Void = { path in
            guard FileManager.default.fileExists(atPath: path) else { return }
            let name = (path as NSString).lastPathComponent
            if self.usedPhotos.contains(name) { try? FileManager.default.removeItem(atPath: path); return }
            self.usedPhotos.insert(name)
            if let cg = BookScanEngine.loadPhoto(URL(fileURLWithPath: path)) {
                DispatchQueue.main.async { self.scanStatus = "📥 Reading the photo…" }
                self.engine?.addStill(cg)
            }
            try? FileManager.default.removeItem(atPath: path)
        }
        // Photos that landed earlier but were never read (e.g. an app restart) go in first.
        let leftovers = ((try? FileManager.default.contentsOfDirectory(atPath: importDir.path)) ?? []).sorted()
        for f in leftovers where !f.hasPrefix(".") { let path = importDir.appendingPathComponent(f).path; lineQueue.async { handle(path) } }
        out.fileHandleForReading.readabilityHandler = { fh in
            let chunk = String(decoding: fh.availableData, as: UTF8.self)
            lineQueue.async {
                pending += chunk
                while let nl = pending.firstIndex(of: "\n") {
                    let line = String(pending[..<nl]); pending = String(pending[pending.index(after: nl)...])
                    if !line.isEmpty { handle(line) }
                }
            }
        }
        p.terminationHandler = { _ in
            out.fileHandleForReading.readabilityHandler = nil
            lineQueue.async { if !pending.isEmpty { handle(pending.trimmingCharacters(in: .whitespacesAndNewlines)); pending = "" } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.runImporter() }   // restart if it ever exits
        }
        do { try p.run(); importer = p } catch {
            DispatchQueue.main.async { self.scanStatus = "⚠️ iphone-import could not start" }
        }
    }

    func startScan() {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd-HHmmss"
        let e = BookScanEngine(bookName: "book-" + f.string(from: Date()),
                               outRoot: NSHomeDirectory() + "/Documents/BookScan")
        e.cropRect = (isScreenDevice && cropChrome) ? Camera.cameraAppViewfinder : nil
        e.onStatus = { s, _ in DispatchQueue.main.async { self.scanStatus = s.trimmingCharacters(in: .whitespacesAndNewlines) } }
        e.onCapture = { _, n in DispatchQueue.main.async { self.scanPages = n } }
        engine = e
        scanPages = 0; scanning = true
        photoMode = isScreenDevice
        if photoMode {
            scanStatus = "📷 Frame the page on the iPhone, press its shutter"
            e.onStatus = { s, _ in DispatchQueue.main.async {
                self.scanStatus = s.hasPrefix("📸") ? "✅ Page \(e.pagesCount) — next page, press the shutter" : s } }
            runImporter()
            return
        }
        scanStatus = "📖 Show me a page"
        videoOut.alwaysDiscardsLateVideoFrames = true
        videoOut.setSampleBufferDelegate(e, queue: frameQ)
        q.async {
            self.session.beginConfiguration()
            if !self.session.outputs.contains(self.videoOut), self.session.canAddOutput(self.videoOut) { self.session.addOutput(self.videoOut) }
            self.session.commitConfiguration()
        }
    }
    func takePageNow() { engine?.takeNow() }
    func undoPage() { engine?.undo(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.scanPages = self.engine?.pagesCount ?? 0 } }
    func togglePause() { engine?.togglePause() }
    func finishScan() {
        videoOut.setSampleBufferDelegate(nil, queue: nil)
        photoMode = false; importer?.terminate(); importer = nil
        guard let e = engine else { return }
        engine = nil; scanning = false
        DispatchQueue.global(qos: .userInitiated).async {
            let n = e.finish()
            DispatchQueue.main.async {
                if n > 0 { NSWorkspace.shared.open(e.pdfURL) } else { try? FileManager.default.removeItem(at: e.bookDir) }
            }
        }
    }
    private var obs: [NSObjectProtocol] = []

    init() {
        AVCaptureDevice.requestAccess(for: .video) { ok in
            guard ok else { return }
            self.q.async { Camera.allowScreenDevices(); self.refresh(pick: nil) }
        }
        let nc = NotificationCenter.default
        obs.append(nc.addObserver(forName: AVCaptureDevice.wasConnectedNotification, object: nil, queue: nil) { n in
            let d = n.object as? AVCaptureDevice   // a newly plugged device becomes the mirror
            self.q.async { self.refresh(pick: d?.uniqueID) }
        })
        obs.append(nc.addObserver(forName: AVCaptureDevice.wasDisconnectedNotification, object: nil, queue: nil) { _ in
            self.q.async { self.refresh(pick: nil) }
        })
        // iOSScreenCaptureAssistant exits when idle; re-assert so a phone shows up when plugged in.
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in self.q.async { Camera.allowScreenDevices() } }
    }

    static func allowScreenDevices() {
        var addr = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyAllowScreenCaptureDevices),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
        var allow: UInt32 = 1
        CMIOObjectSetPropertyData(CMIOObjectID(kCMIOObjectSystemObject), &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &allow)
    }

    private func discover() -> [AVCaptureDevice] {
        var types: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera, .external, .continuityCamera]
        if #available(macOS 14.0, *) { types.append(.deskViewCamera) }
        let video = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .unspecified).devices
        let muxed = AVCaptureDevice.DiscoverySession(deviceTypes: [.external], mediaType: .muxed, position: .unspecified).devices
        var seen = Set<String>()
        return (video + muxed).filter { seen.insert($0.uniqueID).inserted }
    }

    private func refresh(pick: String?) {
        let list = discover()
        let stillThere = list.contains { $0.uniqueID == currentID }
        let target = pick.flatMap { id in list.first { $0.uniqueID == id } }
            ?? (stillThere ? nil : (list.first { $0.deviceType == .builtInWideAngleCamera } ?? list.first))
        DispatchQueue.main.async { self.devices = list }
        if let t = target { use(t) }
    }

    func select(_ id: String) { q.async { if let d = self.discover().first(where: { $0.uniqueID == id }) { self.use(d) } } }

    /// Runs on q.
    private func use(_ d: AVCaptureDevice) {
        guard let input = try? AVCaptureDeviceInput(device: d) else { return }
        session.beginConfiguration()
        session.inputs.forEach { session.removeInput($0) }
        session.sessionPreset = session.canSetSessionPreset(.high) ? .high : session.sessionPreset
        if session.canAddInput(input) { session.addInput(input) }
        session.commitConfiguration()
        if !session.isRunning { session.startRunning() }
        let isWebcam = d.deviceType == .builtInWideAngleCamera
        let screen = d.hasMediaType(.muxed)
        DispatchQueue.main.async {
            self.isScreenDevice = screen
            // The iPhone screen is showing → the shutter scans. No hidden menu to remember.
            if screen && !self.scanning { self.startScan() }
            self.engine?.cropRect = (screen && self.cropChrome) ? Camera.cameraAppViewfinder : nil
            self.currentID = d.uniqueID
            let ud = UserDefaults.standard
            self.flipped = ud.object(forKey: "flip." + d.uniqueID) as? Bool ?? isWebcam
            self.rotation = ud.integer(forKey: "rot." + d.uniqueID)
        }
    }

    func setFlipped(_ v: Bool) { flipped = v; if let id = currentID { UserDefaults.standard.set(v, forKey: "flip." + id) } }
    func rotate(by deg: Int) {
        rotation = ((rotation + deg) % 360 + 360) % 360
        if let id = currentID { UserDefaults.standard.set(rotation, forKey: "rot." + id) }
    }
}

/// The picture: preview layer, aspect-fill, horizontally mirrored.
final class MirrorNSView: NSView {
    let layerPreview: AVCaptureVideoPreviewLayer
    init(session: AVCaptureSession) {
        layerPreview = AVCaptureVideoPreviewLayer(session: session)
        super.init(frame: .zero)
        wantsLayer = true
        layerPreview.videoGravity = .resizeAspectFill
        layer?.addSublayer(layerPreview)
        if let c = layerPreview.connection, c.isVideoMirroringSupported {
            c.automaticallyAdjustsVideoMirroring = false
            c.isVideoMirrored = true
        }
    }
    required init?(coder: NSCoder) { fatalError() }
    var rotation = 0
    override func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let sideways = rotation % 180 != 0
        layerPreview.bounds = CGRect(x: 0, y: 0,
            width: sideways ? bounds.height : bounds.width, height: sideways ? bounds.width : bounds.height)
        layerPreview.position = CGPoint(x: bounds.midX, y: bounds.midY)
        layerPreview.setAffineTransform(CGAffineTransform(rotationAngle: -CGFloat(rotation) * .pi / 180))
        CATransaction.commit()
    }
    override var mouseDownCanMoveWindow: Bool { true }
}

struct MirrorView: NSViewRepresentable {
    let session: AVCaptureSession
    let flipped: Bool
    let rotation: Int
    let fit: Bool
    let deviceID: String?
    func makeNSView(context: Context) -> MirrorNSView { MirrorNSView(session: session) }
    func updateNSView(_ v: MirrorNSView, context: Context) {
        if let c = v.layerPreview.connection, c.isVideoMirroringSupported {
            c.automaticallyAdjustsVideoMirroring = false
            c.isVideoMirrored = flipped
        }
        v.rotation = rotation
        v.layerPreview.videoGravity = fit ? .resizeAspect : .resizeAspectFill
        v.needsLayout = true
    }
}

/// Liquid Glass frame on macOS 26, material frame before that.
struct GlassFrame: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.padding(14).glassEffect(.regular, in: .rect(cornerRadius: 34))
        } else {
            content.padding(14).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 34))
        }
    }
}

struct ContentView: View {
    @ObservedObject var camera: Camera
    @State private var showHelp = false
    var body: some View {
        MirrorView(session: camera.session, flipped: camera.flipped, rotation: camera.rotation, fit: camera.fit, deviceID: camera.currentID)
            .contextMenu {
                Toggle("Flip (mirror)", isOn: Binding(get: { camera.flipped }, set: { camera.setFlipped($0) }))
                Button("Rotate Right ↻") { camera.rotate(by: 90) }
                Button("Rotate Left ↺") { camera.rotate(by: -90) }
                Toggle("Show Whole Picture", isOn: $camera.fit)
                Divider()
                if camera.scanning {
                    Button("Take Page Now") { camera.takePageNow() }
                    Button("Undo Last Page") { camera.undoPage() }
                    Button("Pause / Resume Scan") { camera.togglePause() }
                    Button("Finish Scan — Open PDF (\(camera.scanPages) pages)") { camera.finishScan() }
                } else {
                    Button("Scan Book") { camera.startScan() }
                }
                Divider()
                Section("Camera") {
                    ForEach(camera.devices, id: \.uniqueID) { d in
                        Toggle(d.localizedName, isOn: Binding(
                            get: { camera.currentID == d.uniqueID },
                            set: { if $0 { camera.select(d.uniqueID) } }))
                    }
                }
            }
            .overlay(alignment: .bottom) {
                if camera.scanning {
                    Text(camera.scanPages > 0 ? "\(camera.scanStatus)  ·  \(camera.scanPages) pages" : camera.scanStatus)
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(.black.opacity(0.55), in: Capsule())
                        .padding(.bottom, 14)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .modifier(GlassFrame())
            .padding(6)
            .frame(minWidth: 240, minHeight: 300)
            .ignoresSafeArea()
            .popover(isPresented: $showHelp) {
                AppHelpView(appName: "GlassMirror",
                            tagline: "A mirror in a pane of Liquid Glass. Nothing else.",
                            usage: [("hand.draw", "Drag anywhere to move it; drag an edge to resize"),
                                    ("book", "Right-click ▸ Scan Book. iPhone screen showing: frame + focus in the iPhone Camera app and press ITS shutter — the full-quality photo comes over USB and becomes the next page. Any other camera: hold each page still. Finish Scan opens the searchable PDF (~/Documents/BookScan)."),
                                    ("rotate.right", "Right-click: Rotate Left/Right turns a sideways phone upright and stays that way — remembered per camera. Show Whole Picture stops cropping (e.g. a full book page)."),
                                    ("camera", "Right-click: Flip on/off (webcam starts flipped, a phone does not — text reads right), and pick the camera — webcam, USB camera, Continuity Camera iPhone, or a USB-wired iPhone screen. A newly plugged device takes over by itself.")],
                            note: "Liquid Glass needs macOS 26; older macOS shows a frosted frame.")
            }
            .onReceive(NotificationCenter.default.publisher(for: .showAppHelp)) { _ in showHelp = true }
            .background(WindowStyler())
    }
}

/// Clear, title-less, movable-by-background window: only the glass and the mirror show.
struct WindowStyler: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async {
            guard let w = v.window else { return }
            w.styleMask.insert(.fullSizeContentView)
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            [.closeButton, .miniaturizeButton, .zoomButton].forEach { w.standardWindowButton($0)?.isHidden = true }
            w.isOpaque = false
            w.backgroundColor = .clear
            w.hasShadow = true
            w.isMovableByWindowBackground = true
        }
        return v
    }
    func updateNSView(_ v: NSView, context: Context) {}
}

/// Always show the mirror: no "restore zero windows" at launch; a Dock click reopens it.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { true }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct GlassMirrorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var camera = Camera()
    init() { UserDefaults.standard.register(defaults: ["ApplePersistenceIgnoreState": true]) }
    var body: some Scene {
        WindowGroup("GlassMirror") { ContentView(camera: camera) }
            .defaultSize(width: 420, height: 560)
            .windowStyle(.hiddenTitleBar)
            .commands { AppHelpCommand(appName: "GlassMirror") }
    }
}
