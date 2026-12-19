// GlassMirror.app — a mirror, and nothing else. The front camera fills the window, flipped
// like a real mirror, inside a Liquid Glass frame (macOS 26; blur material on older macOS).
// Drag anywhere to move, resize from the edges. ⌘? = Help. Report card: glassmirror.feature
import SwiftUI
import AVFoundation

final class Camera {
    let session = AVCaptureSession()
    init() {
        AVCaptureDevice.requestAccess(for: .video) { ok in
            guard ok else { return }
            DispatchQueue.global(qos: .userInitiated).async { self.start() }
        }
    }
    private func start() {
        let dev = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
            mediaType: .video, position: .unspecified).devices
        guard let cam = dev.first(where: { $0.deviceType == .builtInWideAngleCamera }) ?? dev.first,
              let input = try? AVCaptureDeviceInput(device: cam) else { return }
        session.beginConfiguration()
        session.sessionPreset = .high
        if session.canAddInput(input) { session.addInput(input) }
        session.commitConfiguration()
        session.startRunning()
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
    override func layout() { super.layout(); layerPreview.frame = bounds }
    override var mouseDownCanMoveWindow: Bool { true }
}

struct MirrorView: NSViewRepresentable {
    let session: AVCaptureSession
    func makeNSView(context: Context) -> MirrorNSView { MirrorNSView(session: session) }
    func updateNSView(_ v: MirrorNSView, context: Context) {}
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
    let session: AVCaptureSession
    @State private var showHelp = false
    var body: some View {
        MirrorView(session: session)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .modifier(GlassFrame())
            .padding(6)
            .frame(minWidth: 240, minHeight: 300)
            .ignoresSafeArea()
            .popover(isPresented: $showHelp) {
                AppHelpView(appName: "GlassMirror",
                            tagline: "A mirror in a pane of Liquid Glass. Nothing else.",
                            usage: [("hand.draw", "Drag anywhere to move it; drag an edge to resize"),
                                    ("camera", "Uses the Mac's camera, flipped like a real mirror")],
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
    private let camera = Camera()
    var body: some Scene {
        WindowGroup("GlassMirror") { ContentView(session: camera.session) }
            .defaultSize(width: 420, height: 560)
            .windowStyle(.hiddenTitleBar)
            .commands { AppHelpCommand(appName: "GlassMirror") }
    }
}
