// SayTVMac — everything only the Mac can do, driving the shared SayTVModel:
//   · hears you, all the time, in English and Finnish (shared/ContinuousDictation.swift)
//   · draws pictures on request with Apple's on-device image generator (Image Playground)
//   · copies its picture to SayTV apps on Apple TVs (SayTVRelay)
//   · moves its window onto an AirPlay display when one appears
//
// FEATURE-CARD >> features/saytv.feature
#if os(macOS)
import AppKit
import SwiftUI
import ImagePlayground

final class SayTVMac {
    private unowned let model: SayTVModel
    private let relay = SayTVRelay()
    private let ear: ContinuousDictation
    private var paintJob: Task<Void, Never>?

    init(model: SayTVModel) {
        self.model = model
        let saved = ProcessInfo.processInfo.environment["SAYTV_LANG"] ?? UserDefaults.standard.string(forKey: "language")
        ear = ContinuousDictation(locales: [("en", "en-US"), ("fi", "fi-FI")], active: saved)
    }

    func start() {
        model.route = { [weak self] raw in self?.route(raw) }
        model.onShow = { [weak self] s in self?.relay.send(s.setPath) }
        relay.onChange = { [weak self] names in
            guard let self else { return }
            let fresh = !names.isEmpty && names != self.model.tvNames
            self.model.tvNames = names
            if fresh { self.relay.send(self.model.state.setPath) }   // a TV that just appeared gets the current picture
        }
        relay.start()
        startListening()
        watchScreens()
    }

    // MARK: listening

    private func startListening() {
        let meter = model.meter
        meter.language = ear.active
        ear.vocabulary = SayState.vocabulary
        ear.onLevel = { level in meter.level = level }
        ear.onProblem = { problem in
            meter.problem = problem
            meter.listening = problem == nil
        }
        model.typed = { [weak self] text in
            guard let self else { return }
            if let prompt = SayState.typedPicture(text) {
                self.log("typed “\(text)” → drawing “\(prompt)”")
                self.draw(prompt)
            } else {
                self.log("typed “\(text)”")
                self.model.hear(text)
            }
        }
        ear.onEvent = { [weak self] line in self?.log(line) }
        ear.patience = { SayState.wantsMore($0) ? 1.5 : 0.6 }     // "draw a …" gets time to finish
        ear.onLanguage = { code in
            meter.language = code
            UserDefaults.standard.set(code, forKey: "language")
        }
        // Shapes, colours and flags appear while you are still speaking…
        ear.onPartial = { [weak self] text, _ in
            meter.partial = text
            self?.model.hear(text)
        }
        // …a picture is drawn when the sentence is finished, so the whole request is known.
        ear.onUtterance = { [weak self] text, language in
            guard let self else { return true }
            meter.partial = ""
            var understood = self.model.hear(text)
            if let prompt = SayState.imagePrompt(text) {
                self.log("drawing “\(prompt)”")
                self.draw(prompt)
                understood = true
            }
            if let wanted = SayState.languageSwitch(text), wanted != language {
                self.ear.setLanguage(wanted)       // "Finnish" said in English, "englanti" said in Finnish
            }
            return understood                      // false → the same audio is tried in the other language
        }
        ear.start()
    }

    /// The last things that happened, newest last: `saytv log` (why did it not hear me?).
    private var events: [String] = []
    private func log(_ line: String) {
        let stamp = Date().formatted(date: .omitted, time: .standard)
        events.append("\(stamp)  \(line)")
        if events.count > 60 { events.removeFirst(events.count - 60) }
    }

    // MARK: pictures

    /// Show the prompt at once, then the picture when the generator has made it.
    func draw(_ prompt: String) {
        var s = SayState()
        s.color = model.state.color
        s.picture = prompt
        s.heard = prompt
        model.show(s)
        model.image = nil
        model.pictureProblem = nil
        paintJob?.cancel()
        paintJob = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let english = SayState.englishPrompt(prompt)      // the generator reads English
                if english.changed { self.log("picture words in English: “\(english.text)”") }
                let image = try await SayTVPainter.paint(english.text)
                if self.model.state.picture == prompt { withAnimation(.easeOut(duration: 0.6)) { self.model.image = image } }
            } catch is CancellationError {
            } catch {
                if self.model.state.picture == prompt { self.model.pictureProblem = SayTVPainter.explain(error) }
            }
        }
    }

    // MARK: HTTP routes of the Mac app (bin/saytv)

    private func route(_ raw: String) -> String? {
        guard let req = SayHTTP.parse(raw) else { return nil }
        switch req.path {
        case "/draw":
            guard let prompt = req.query["prompt"], !prompt.isEmpty else { return SayHTTP.response("{\"error\":\"no prompt\"}") }
            draw(prompt)
            return SayHTTP.response(model.state.json)
        case "/snapshot":
            // The canvas as it is now, written to a PNG (works when the window is covered).
            guard let path = req.query["path"] else { return SayHTTP.response("{\"error\":\"no path\"}") }
            let model = self.model
            let tiff = MainActor.assumeIsolated {      // requests are handled on the main queue
                ImageRenderer(content: SayTVView(model: model).frame(width: 1920, height: 1080)).nsImage?.tiffRepresentation
            }
            guard let tiff,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]),
                  (try? png.write(to: URL(fileURLWithPath: path))) != nil
            else { return SayHTTP.response("{\"error\":\"could not write\"}") }
            return SayHTTP.response("{\"written\":true}")
        case "/type":                              // as if typed into the window
            model.typed?(req.query["text"] ?? "")
            return SayHTTP.response(model.state.json)
        case "/log":
            let lines = events.map { "\"" + $0.replacingOccurrences(of: "\\", with: "").replacingOccurrences(of: "\"", with: "'") + "\"" }
            return SayHTTP.response("{\"log\":[" + lines.joined(separator: ",") + "]}")
        case "/lang":
            if let code = req.query["set"] { ear.setLanguage(code) }
            return SayHTTP.response("{\"language\":\"\(ear.active)\"}")
        case "/status":
            let m = model.meter
            var line = m.problem ?? "listening (\(m.language == "fi" ? "suomi" : "English"))"
            line += model.tvNames.isEmpty ? " · no SayTV app on a TV in sight" : " · drawing on: " + model.tvNames.joined(separator: ", ")
            if model.state.picture != nil {
                line += model.image != nil ? " · picture shown" : " · picture: " + (model.pictureProblem ?? "being drawn")
            }
            return SayHTTP.response("{\"status\":\"\(line.replacingOccurrences(of: "\"", with: "'"))\"}")
        case "/screen":
            let window = NSApp.windows.first(where: { $0.canBecomeMain })
            if req.query["home"] == "1", let window, window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
            if req.query["tv"] == "1" { placeWindow() }
            let screens = NSScreen.screens.map { "\"\($0.localizedName)\"" }.joined(separator: ",")
            let full = window?.styleMask.contains(.fullScreen) ?? false
            return SayHTTP.response("{\"screens\":[\(screens)],\"window_on\":\"\(window?.screen?.localizedName ?? "")\",\"fullscreen\":\(full)}")
        default:
            return nil
        }
    }

    // MARK: the AirPlay display

    // When a second screen appears (an Apple TV over AirPlay), the window goes there, full
    // screen. When it goes away, the window comes back.
    private func watchScreens() {
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self?.placeWindow() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in self?.placeWindow() }
    }

    /// AirPlay connects as a MIRROR of the Mac's screen. Turn it into a separate display
    /// (public CoreGraphics call, same as "Use As Separate Display"). True when it changed something.
    private func unmirror() -> Bool {
        var count: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        guard CGGetOnlineDisplayList(8, &ids, &count) == .success, count > 1 else { return false }
        let online = ids.prefix(Int(count))
        guard online.contains(where: { CGDisplayIsInMirrorSet($0) != 0 }) else { return false }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { return false }
        for id in online { CGConfigureDisplayMirrorOfDisplay(config, id, kCGNullDirectDisplay) }
        return CGCompleteDisplayConfiguration(config, .forSession) == .success
    }

    private func placeWindow() {
        if unmirror() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in self?.placeWindow() }
            return
        }
        guard let w = NSApp.windows.first(where: { $0.canBecomeMain }) else { return }
        let external = NSScreen.screens.first { screen in
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            else { return false }
            return CGDisplayIsBuiltin(id) == 0
        }
        let full = w.styleMask.contains(.fullScreen)
        if let external {
            guard w.screen != external else {
                if !full { w.toggleFullScreen(nil) }
                return
            }
            if full {                       // leave full screen first, then move on the next pass
                w.toggleFullScreen(nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.placeWindow() }
                return
            }
            w.setFrame(external.frame.insetBy(dx: 100, dy: 100), display: true)
            w.orderFrontRegardless()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { w.toggleFullScreen(nil) }
        } else if full {
            w.toggleFullScreen(nil)
        }
    }
}

/// Apple's on-device image generator (Image Playground, macOS 15.4+, Apple Intelligence on).
enum SayTVPainter {
    struct Unavailable: Error { let why: String }

    @MainActor static func paint(_ prompt: String) async throws -> CGImage {
        guard #available(macOS 15.4, *) else { throw Unavailable(why: "Pictures need macOS 15.4 or later.") }
        do {
            return try await generate(prompt)
        } catch let error as ImageCreator.Error where "\(error)".contains("backgroundCreationForbidden") {
            // The generator only works for the app in front. You asked aloud, so come forward and try once more.
            NSApp.activate(ignoringOtherApps: true)
            try await Task.sleep(nanoseconds: 600_000_000)
            return try await generate(prompt)
        }
    }

    @available(macOS 15.4, *)
    @MainActor private static func generate(_ prompt: String) async throws -> CGImage {
        let creator = try await ImageCreator()
        let styles = creator.availableStyles
        guard let style = styles.first(where: { $0 == .illustration }) ?? styles.first else {
            throw Unavailable(why: "No picture style is available on this Mac.")
        }
        for try await created in creator.images(for: [.text(prompt)], style: style, limit: 1) {
            return created.cgImage
        }
        throw Unavailable(why: "The generator returned no picture.")
    }

    static func explain(_ error: Error) -> String {
        if let u = error as? Unavailable { return u.why }
        let text = "\(error)"
        if text.contains("notSupported") { return "This Mac cannot generate pictures." }
        if text.contains("unavailable") { return "Picture generation is off: switch on Apple Intelligence in System Settings." }
        if text.contains("backgroundCreationForbidden") { return "Click the SayTV window, then ask again: it can only draw while it is in front." }
        if text.contains("creationFailed") || text.contains("unsupportedLanguage") { return "The generator could not draw that. Try other words: it knows English best." }
        return "Could not draw that (\(text))."
    }
}
#endif
