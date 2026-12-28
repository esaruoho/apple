// SayTV — say a word, the TV draws it. This file is the app for BOTH targets:
//   tvOS  → the real thing on the Apple TV (SayTV.xcodeproj)
//   macOS → SayTVPreview.app, the same view in a window, for testing without a TV
//           (also: SayTVPreview --render "red circle" out.png draws one frame to a file)
//
// FEATURE-CARD >> features/saytv.feature
import SwiftUI

@main
struct SayTVApp: App {
    @StateObject private var model = SayTVModel()
    @State private var showHelp = false

    init() {
        #if os(macOS)
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--render"), args.count > i + 2 {
            SayTVApp.render(text: args[i + 1], to: args[i + 2], help: args.contains("--help-panel"))
            exit(0)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            root
                .onAppear {
                    model.start()
                    #if os(tvOS)
                    UIApplication.shared.isIdleTimerDisabled = true   // no screensaver over the shape
                    #endif
                }
        }
        #if os(macOS)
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
            .frame(minWidth: 640, minHeight: 360)
            .toolbar {
                Button { showHelp.toggle() } label: { Image(systemName: "questionmark.circle") }
                    .popover(isPresented: $showHelp) {
                        AppHelpView(appName: "SayTV",
                                    tagline: "Say a word and the Apple TV draws it. This window is the Mac preview of the TV app.",
                                    usage: [("tv", "saytv on — wake the Apple TV and open SayTV"),
                                            ("mic", "saytv listen — say “circle”, “red star”, “clear”"),
                                            ("keyboard", "saytv circle — send a word without speaking")],
                                    note: "tvOS apps cannot use a microphone, so the Mac listens and sends the word.")
                    }
            }
            .onReceive(NotificationCenter.default.publisher(for: .showAppHelp)) { _ in showHelp = true }
        #endif
    }

    #if os(macOS)
    @MainActor static func render(text: String, to path: String, help: Bool) {
        let m = SayTVModel()
        m.state.apply(text)
        let r = ImageRenderer(content: SayTVView(model: m, showHelp: help).frame(width: 1920, height: 1080))
        guard let img = r.nsImage, let tiff = img.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
            FileHandle.standardError.write("render failed\n".data(using: .utf8)!); exit(1)
        }
        try? png.write(to: URL(fileURLWithPath: path))
    }
    #endif
}
