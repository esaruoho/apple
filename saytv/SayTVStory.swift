// SayTVStory — the visual story "This is planet Earth" inside the SayTV window (Mac only).
// The story is a web page (three.js, ten scenes) kept in stories/earth/ and copied into the app
// by build.sh. SayTV shows it in a web view and steers it by voice: SayStory in SayTVCore.swift
// maps the words ("rain", "salama", "pisara", "next"…) to scenes, and this file tells the page.
//
// The page is served through its own address scheme, saytv-story://earth/…, because a web view
// refuses to load JavaScript modules straight from files.
//
// FEATURE-CARD >> features/saytv.feature
#if os(macOS)
import SwiftUI
import WebKit

final class StoryFiles: NSObject, WKURLSchemeHandler {
    static let scheme = "saytv-story"

    /// Where the stories are: SAYTV_STORIES (for trying one out), else inside the app.
    static var root: URL? {
        if let env = ProcessInfo.processInfo.environment["SAYTV_STORIES"] { return URL(fileURLWithPath: env) }
        return Bundle.main.resourceURL?.appendingPathComponent("stories")
    }

    static func has(_ story: String) -> Bool {
        guard let root else { return false }
        return FileManager.default.fileExists(atPath: root.appendingPathComponent(story).appendingPathComponent("index.html").path)
    }

    private static let types = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "css": "text/css; charset=utf-8",
                                "jpg": "image/jpeg", "jpeg": "image/jpeg", "png": "image/png", "json": "application/json", "svg": "image/svg+xml"]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, let root = Self.root?.standardizedFileURL, let story = url.host else {
            task.didFailWithError(URLError(.badURL)); return
        }
        let path = (url.path.isEmpty || url.path == "/") ? "index.html" : String(url.path.dropFirst())
        let file = root.appendingPathComponent(story).appendingPathComponent(path).standardizedFileURL
        guard file.path.hasPrefix(root.path + "/"), let data = try? Data(contentsOf: file) else {   // never outside the stories folder
            task.didFailWithError(URLError(.fileDoesNotExist)); return
        }
        let type = Self.types[file.pathExtension.lowercased()] ?? "application/octet-stream"
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": type, "Content-Length": "\(data.count)",
                                                      "Access-Control-Allow-Origin": "*"])!
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

/// The one web view that plays the story. It is made the first time a story word is heard and
/// kept afterwards, so coming back to the story is instant.
@MainActor final class StoryStage: NSObject, WKNavigationDelegate {
    static let shared = StoryStage()
    static let story = "earth"

    private(set) lazy var web: WKWebView = {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(StoryFiles(), forURLScheme: StoryFiles.scheme)
        let w = StoryWebView(frame: .zero, configuration: config)
        w.navigationDelegate = self
        w.underPageBackgroundColor = .black
        return w
    }()
    private var asked = false, ready = false
    private var scene = 0, shownScene: Int? = nil
    private var stirs = 0, shownStirs = 0

    func show(scene: Int, stirs: Int) {
        self.scene = scene
        if shownScene == nil { shownStirs = stirs }      // old stirs are not replayed
        self.stirs = stirs
        if !asked {
            asked = true
            web.load(URLRequest(url: URL(string: "\(StoryFiles.scheme)://\(Self.story)/index.html?tv=1")!))
        }
        tell()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        ready = true
        tell()
    }

    private func tell() {
        guard ready else { return }
        var js = ""
        if shownScene != scene {
            js += "window.story && story.go(\(scene), \(shownScene == nil ? "true" : "false"));"   // the first scene appears at once
            shownScene = scene
        }
        if shownStirs != stirs {
            js += "window.story && story.kick();"
            shownStirs = stirs
        }
        if !js.isEmpty { web.evaluateJavaScript(js) }
    }

    /// The story as it looks now, written to a PNG (`saytv` /storyshot, for checking it).
    func snapshot(to path: String) {
        web.takeSnapshot(with: nil) { image, _ in
            guard let tiff = image?.tiffRepresentation,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
            try? png.write(to: URL(fileURLWithPath: path))
        }
    }
}

/// The story's web view takes the mouse (drag the globe, stir the glass) but never the keyboard:
/// the typing line keeps it, so words can still be typed while the story is on.
final class StoryWebView: WKWebView {
    override var acceptsFirstResponder: Bool { false }
}

struct StoryView: NSViewRepresentable {
    let scene: Int
    let stirs: Int

    func makeNSView(context: Context) -> WKWebView {
        StoryStage.shared.show(scene: scene, stirs: stirs)
        return StoryStage.shared.web
    }

    func updateNSView(_ view: WKWebView, context: Context) {
        StoryStage.shared.show(scene: scene, stirs: stirs)
    }
}

/// What the window shows while a story scene is on: the story, or why it cannot be shown.
struct StoryLayer: View {
    let scene: Int
    let stirs: Int

    var body: some View {
        if StoryFiles.has(StoryStage.story) {
            StoryView(scene: scene, stirs: stirs).ignoresSafeArea()
        } else {
            Text("The story is not in this build of SayTV.\nPut it in saytv/stories/earth and run build.sh again.")
                .font(.system(size: 22, weight: .medium, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.8))
        }
    }
}
#endif
