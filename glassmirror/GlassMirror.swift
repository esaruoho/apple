// GlassMirror.app — a mirror, and nothing else. The front camera fills the window, flipped
// like a real mirror, inside a Liquid Glass frame (macOS 26; blur material on older macOS).
// Drag anywhere to move, resize from the edges. ⌘? = Help. Report card: glassmirror.feature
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
        DispatchQueue.main.async {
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
                Section("Camera") {
                    ForEach(camera.devices, id: \.uniqueID) { d in
                        Toggle(d.localizedName, isOn: Binding(
                            get: { camera.currentID == d.uniqueID },
                            set: { if $0 { camera.select(d.uniqueID) } }))
                    }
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

@main
struct GlassMirrorApp: App {
    @StateObject private var camera = Camera()
    var body: some Scene {
        WindowGroup("GlassMirror") { ContentView(camera: camera) }
            .defaultSize(width: 420, height: 560)
            .windowStyle(.hiddenTitleBar)
            .commands { AppHelpCommand(appName: "GlassMirror") }
    }
}
