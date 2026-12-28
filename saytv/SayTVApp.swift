// SayTV — a canvas you speak to. This file is the app for BOTH targets:
//   macOS → SayTV.app: listens (English and Finnish), draws shapes, flags and generated
//           pictures, sends the picture to SayTV apps on Apple TVs, and moves onto an
//           AirPlay display when one appears ("saytv go").
//           (also: SayTV --render "red circle" out.png draws one frame; --icon <dir> the icon)
//   tvOS  → the same canvas as an app on the Apple TV, drawing what the Mac sends
//
// FEATURE-CARD >> features/saytv.feature
import SwiftUI

@main
struct SayTVApp: App {
    @State private var model = SayTVModel()
    @State private var showHelp = false

    init() {
        #if os(macOS)
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--render"), args.count > i + 2 {
            SayTVApp.render(text: args[i + 1], to: args[i + 2], help: args.contains("--help-panel"))
            exit(0)
        }
        if let i = args.firstIndex(of: "--icon"), args.count > i + 1 {
            SayTVApp.renderIcon(into: args[i + 1])
            exit(0)
        }
        #endif
        // Start with the app, not with the window: a Mac app opened in the background
        // gets no window until it is brought forward, and it should be listening anyway.
        let model = _model.wrappedValue
        DispatchQueue.main.async { model.start() }
    }

    var body: some Scene {
        WindowGroup {
            root
                .onAppear {
                    #if os(tvOS)
                    UIApplication.shared.isIdleTimerDisabled = true   // no screensaver over the picture
                    #endif
                }
        }
        #if os(macOS)
        .windowStyle(.hiddenTitleBar)          // nothing but the canvas
        .defaultSize(width: 1040, height: 640)
        .commands { AppHelpCommand(appName: "SayTV") }
        #endif
    }

    @ViewBuilder private var root: some View {
        #if os(tvOS)
        SayTVView(model: model, showHelp: showHelp)
            .focusable()
            .onPlayPauseCommand { showHelp.toggle() }
        #else
        SayTVView(model: model, showHelp: false)
            .frame(minWidth: 640, minHeight: 400)
            .overlay(alignment: .bottomTrailing) {
                Button { showHelp.toggle() } label: {
                    Image(systemName: "questionmark.circle.fill").font(.system(size: 20))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white.opacity(0.35))
                .padding(14)
                .help("SayTV Help")
                .popover(isPresented: $showHelp) {
                    AppHelpView(appName: "SayTV",
                                tagline: "A canvas you speak to. Say a word and it is drawn; an Apple TV running SayTV draws the same.",
                                usage: [("mic", "Say “circle”, “red star”, “blue heart”, “clear” — or “ympyrä”, “punainen tähti”, “tyhjennä”"),
                                        ("flag", "Say “Finland”, “Suomi”, “ruotsi”, “Japan” for a flag"),
                                        ("sparkles", "Say “draw a fox in the snow” / “piirrä kettu lumessa” for a generated picture"),
                                        ("globe", "English and Finnish both work: it follows the language you speak"),
                                        ("tv", "saytv go — show this on an Apple TV over AirPlay")],
                                note: "Listening and drawing happen on this Mac. Pictures use Apple Intelligence (Image Playground).")
                }
            }
            .overlay(alignment: .bottom) { TypeBar { model.typed?($0) } }
            .onReceive(NotificationCenter.default.publisher(for: .showAppHelp)) { _ in showHelp = true }
        #endif
    }

    #if os(macOS)
    @MainActor static func render(text: String, to path: String, help: Bool) {
        let m = SayTVModel()
        if text.hasPrefix("draw:") {                 // the wait for a generated picture
            m.state.picture = String(text.dropFirst(5)); m.state.heard = m.state.picture ?? ""
        } else {
            m.state.apply(text)
        }
        m.meter.listening = true
        m.meter.level = 0.5
        m.meter.partial = text.hasPrefix("draw:") ? "" : text
        write(SayTVView(model: m, showHelp: help).frame(width: 1920, height: 1080), to: path)
    }

    /// Every icon size drawn at its own size (never scaled from one master).
    @MainActor static func renderIcon(into dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128),
                           ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
            write(SayTVIcon(size: CGFloat(px)), to: "\(dir)/icon_\(name).png")
        }
    }

    @MainActor private static func write(_ view: some View, to path: String) {
        let renderer = ImageRenderer(content: view)
        guard let img = renderer.nsImage, let tiff = img.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
            FileHandle.standardError.write("render failed\n".data(using: .utf8)!); exit(1)
        }
        try? png.write(to: URL(fileURLWithPath: path))
    }
    #endif
}

#if os(macOS)
/// The line at the bottom of the Mac window: type instead of speaking, in English or Finnish.
/// It has the keyboard from the start, so typing just works.
struct TypeBar: View {
    let send: (String) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "keyboard").foregroundStyle(.white.opacity(0.4))
            TextField("Type it: red star, piirrä kettu lumessa, Suomi…", text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
                .focused($focused)
                .onSubmit {
                    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !t.isEmpty { send(t) }
                    text = ""
                    focused = true
                }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: 440)
        .background(Capsule().fill(Color.black.opacity(0.35)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(focused ? 0.28 : 0.12), lineWidth: 1))
        .padding(.bottom, 12)
        .onAppear { focused = true }
    }
}
#endif
