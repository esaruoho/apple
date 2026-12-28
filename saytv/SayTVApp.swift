// SayTV — say a word, the TV draws it. This file is the app for BOTH targets:
//   macOS → SayTV.app: listens on the Mac's microphone and draws in its window. Send the
//           Mac's screen to an Apple TV over AirPlay ("saytv go") and the window moves
//           there, full screen. Needs nothing installed on the TV, so any Apple TV works.
//           (also: SayTV --render "red circle" out.png draws one frame to a file)
//   tvOS  → the same picture as an app on the Apple TV itself (needs pairing + install)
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
                                    tagline: "Say a word and it is drawn here. Send it to an Apple TV with AirPlay and the TV shows it.",
                                    usage: [("mic", "Say “circle”, “red star”, “blue heart”, “clear”"),
                                            ("tv", "saytv go — show this on the Apple TV (AirPlay, any Apple TV)"),
                                            ("keyboard", "saytv circle — send a word without speaking")],
                                    note: "The Mac listens (on-device) because Apple TV apps get no microphone.")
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
