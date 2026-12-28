// SayTVView — what the TV shows: one big shape on black. Shared by the tvOS app
// and the Mac preview (same code, so a Mac screenshot shows what the TV draws).
//
// FEATURE-CARD >> features/saytv.feature
import SwiftUI

final class SayTVModel: ObservableObject {
    @Published var state = SayState()
    @Published var status = "starting…"
    let server = SayTVServer()

    func start() {
        server.onStatus = { [weak self] s in if self?.status == "starting…" { self?.status = s } }
        server.onRequest = { [weak self] raw in
            guard let self else { return SayHTTP.response("{}") }
            #if os(macOS)
            if raw.hasPrefix("GET /screen") {
                if raw.contains("home=1"), let w = NSApp.windows.first(where: { $0.canBecomeMain }),
                   w.styleMask.contains(.fullScreen) { w.toggleFullScreen(nil) }
                if raw.contains("tv=1") { self.placeWindow() }
                let screens = NSScreen.screens.map { "\"\($0.localizedName)\"" }.joined(separator: ",")
                let full = NSApp.windows.first(where: { $0.canBecomeMain })?.styleMask.contains(.fullScreen) ?? false
                let on = NSApp.windows.first(where: { $0.canBecomeMain })?.screen?.localizedName ?? ""
                return SayHTTP.response("{\"screens\":[\(screens)],\"window_on\":\"\(on)\",\"fullscreen\":\(full)}")
            }
            if raw.hasPrefix("GET /lang"), let req = SayHTTP.parse(raw), let code = req.query["set"] {
                self.setLanguage(code)
                return SayHTTP.response("{\"language\":\"\(self.active)\"}")
            }
            #endif
            if raw.hasPrefix("GET /status") {       // plain-language health line, for `saytv status`
                var line = self.status.replacingOccurrences(of: "\"", with: "'")
                #if os(macOS)
                line += self.tvNames.isEmpty ? " · no SayTV app on a TV in sight"
                                             : " · drawing on: " + self.tvNames.joined(separator: ", ")
                #endif
                return SayHTTP.response("{\"status\":\"\(line)\"}")
            }
            var s = self.state
            let (reply, _) = SayHTTP.handle(raw, state: &s)
            self.show(s)
            return reply
        }
        server.start()
        #if os(macOS)
        relay.onChange = { [weak self] names in
            guard let self else { return }
            let fresh = !names.isEmpty && names != self.tvNames
            self.tvNames = names
            if fresh { self.relay.send(self.state.setPath) }     // a TV that just appeared gets the current picture
        }
        relay.start()
        startListening()
        watchScreens()
        #endif
    }

    private func show(_ s: SayState) {
        guard s != state else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { state = s }
        #if os(macOS)
        relay.send(s.setPath)          // every SayTV app on an Apple TV draws the same
        #endif
    }

    #if os(macOS)
    let relay = SayTVRelay()
    @Published var tvNames: [String] = []
    #endif

    #if os(macOS)
    // The Mac app hears the word itself (tvOS gives apps no microphone, the Mac does).
    // shared/Dictation.swift is the one on-device speech engine; Speech ends a request
    // after about a minute and after each final result, so it is restarted for ever.
    // macOS runs ONE on-device recognition at a time (a second one silences the first:
    // kAFAssistantErrorDomain 1101/1110), so there is one language at a time. Say "suomi" /
    // "Finnish" or "englanti" / "English" to switch, or `saytv lang fi`. The choice is kept.
    private struct Language { let code, name, locale, hint: String }
    private let languages = [
        Language(code: "en", name: "English", locale: "en-US", hint: "say a shape · say “Finnish” for suomi"),
        Language(code: "fi", name: "suomi", locale: "fi-FI", hint: "sano muoto · sano “englanti” for English"),
    ]
    private var ears: [String: OnDeviceDictation] = [:]
    private var active = "en"
    private var lastUnderstood: [String] = []
    private var recycle: Timer?

    private func startListening() {
        active = ProcessInfo.processInfo.environment["SAYTV_LANG"]
            ?? UserDefaults.standard.string(forKey: "language") ?? "en"
        if !languages.contains(where: { $0.code == active }) { active = "en" }
        for lang in languages {
            let d = OnDeviceDictation(locale: Locale(identifier: lang.locale))
            ears[lang.code] = d
            d.onText = { [weak self] text, isFinal in
                guard let self, self.active == lang.code else { return }
                let understood = SayState.understood(text)
                if understood != self.lastUnderstood {       // only genuinely new words count
                    self.lastUnderstood = understood
                    var s = self.state
                    s.apply(text)
                    self.show(s)                             // a language name shows its flag…
                    if let other = SayState.languageSwitch(text), other != self.active {
                        self.setLanguage(other)              // …and switches the listening language
                        return
                    }
                }
                if isFinal { d.stop() }
            }
            d.onError = { [weak self] msg in
                guard let self, self.active == lang.code else { return }
                self.status = msg.replacingOccurrences(of: "\n", with: " ")
            }
            d.onStateChange = { [weak self] running in
                guard let self else { return }
                if running { self.status = "listening in \(lang.name): \(lang.hint)" }
                else {
                    self.lastUnderstood = []
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.listenNow() }
                }
            }
        }
        ears[active]?.authorizeThenStart()
        recycle = Timer.scheduledTimer(withTimeInterval: 40, repeats: true) { [weak self] _ in
            guard let self, let d = self.ears[self.active] else { return }
            if d.isRunning { d.stop() } else { d.start() }      // stop() restarts through onStateChange
        }
    }

    /// Start the active language's ear, unless one is already running.
    private func listenNow() {
        guard !ears.values.contains(where: { $0.isRunning }) else { return }
        ears[active]?.start()
    }

    func setLanguage(_ code: String) {
        guard languages.contains(where: { $0.code == code }) else { return }
        active = code
        UserDefaults.standard.set(code, forKey: "language")
        let running = ears.values.filter { $0.isRunning }
        if running.isEmpty { listenNow() } else { running.forEach { $0.stop() } }   // stop → restart in the new language
    }

    // When a second screen appears (an Apple TV over AirPlay, "use as separate display"),
    // the window goes there, full screen. When it goes away, the window comes back.
    private func watchScreens() {
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self?.placeWindow() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in self?.placeWindow() }
    }

    /// AirPlay connects as a MIRROR of the Mac's screen: the TV would show the whole Mac and
    /// the Mac would be taken over by this window. Turn it into a separate display instead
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
                w.toolbar?.isVisible = false
                if !full { w.toggleFullScreen(nil) }
                return
            }
            if full {                       // leave full screen first, then move on the next pass
                w.toggleFullScreen(nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.placeWindow() }
                return
            }
            w.toolbar?.isVisible = false            // nothing but the picture on the TV
            w.setFrame(external.frame.insetBy(dx: 100, dy: 100), display: true)
            w.orderFrontRegardless()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { w.toggleFullScreen(nil) }
        } else {
            if full { w.toggleFullScreen(nil) }
            w.toolbar?.isVisible = true
        }
    }
    #endif
}

extension SayColor {
    var color: Color {
        switch self {
        case .white: return .white
        case .red: return Color(red: 1.0, green: 0.25, blue: 0.25)
        case .green: return Color(red: 0.25, green: 0.9, blue: 0.4)
        case .blue: return Color(red: 0.3, green: 0.55, blue: 1.0)
        case .yellow: return Color(red: 1.0, green: 0.88, blue: 0.2)
        case .orange: return Color(red: 1.0, green: 0.6, blue: 0.15)
        case .purple: return Color(red: 0.7, green: 0.4, blue: 1.0)
        case .pink: return Color(red: 1.0, green: 0.45, blue: 0.75)
        }
    }
}

/// Every shape drawn as a path inside a square, so they all sit the same size.
struct SayShapePath: Shape {
    let shape: SayShape

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let r = CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
        let c = CGPoint(x: r.midX, y: r.midY)
        func polygon(_ n: Int, radius: CGFloat, inner: CGFloat? = nil, rotate: CGFloat = -.pi / 2) -> Path {
            var p = Path()
            let count = inner == nil ? n : n * 2
            for i in 0..<count {
                let rad = (inner != nil && i % 2 == 1) ? inner! : radius
                let a = rotate + CGFloat(i) * 2 * .pi / CGFloat(count)
                let pt = CGPoint(x: c.x + cos(a) * rad, y: c.y + sin(a) * rad)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            return p
        }
        switch shape {
        case .circle: return Path(ellipseIn: r)
        case .square: return Path(r.insetBy(dx: side * 0.07, dy: side * 0.07))
        case .triangle: return polygon(3, radius: side / 2).offsetBy(dx: 0, dy: side * 0.1)
        case .star: return polygon(5, radius: side / 2, inner: side * 0.2)
        case .diamond: return polygon(4, radius: side / 2)
        case .hexagon: return polygon(6, radius: side / 2, rotate: 0)
        case .heart:
            var p = Path()
            let w = r.width, h = r.height, x = r.minX, y = r.minY
            p.move(to: CGPoint(x: x + w * 0.5, y: y + h * 0.95))
            p.addCurve(to: CGPoint(x: x, y: y + h * 0.32),
                       control1: CGPoint(x: x + w * 0.1, y: y + h * 0.7),
                       control2: CGPoint(x: x, y: y + h * 0.5))
            p.addArc(center: CGPoint(x: x + w * 0.25, y: y + h * 0.3), radius: w * 0.25,
                     startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addArc(center: CGPoint(x: x + w * 0.75, y: y + h * 0.3), radius: w * 0.25,
                     startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addCurve(to: CGPoint(x: x + w * 0.5, y: y + h * 0.95),
                       control1: CGPoint(x: x + w, y: y + h * 0.5),
                       control2: CGPoint(x: x + w * 0.9, y: y + h * 0.7))
            p.closeSubpath()
            return p
        }
    }
}

struct SayTVView: View {
    @ObservedObject var model: SayTVModel
    var showHelp: Bool = false

    var body: some View {
        GeometryReader { geo in
            let unit = min(geo.size.width, geo.size.height)
            ZStack {
                Color.black.ignoresSafeArea()
                if model.state.shape == nil && model.state.flag == nil {
                    VStack(spacing: unit * 0.03) {
                        Text("SayTV").font(.system(size: unit * 0.09, weight: .bold))
                        Text("Say a shape: " + SayShape.allCases.map(\.rawValue).joined(separator: " · "))
                            .font(.system(size: unit * 0.032))
                        Text(model.status).font(.system(size: unit * 0.022)).opacity(0.5)
                    }
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                } else {
                    // The picture on top, and under it what was heard, as wide as the screen allows.
                    VStack(spacing: 0) {
                        ZStack {
                            if let shape = model.state.shape {
                                SayShapePath(shape: shape)
                                    .fill(model.state.color.color)
                                    .frame(width: unit * 0.56, height: unit * 0.56)
                                    .id(shape)
                                    .transition(.scale(scale: 0.2).combined(with: .opacity))
                            } else if let flag = model.state.flag {
                                Text(flag)
                                    .font(.system(size: unit * 0.5))
                                    .id(flag)
                                    .transition(.scale(scale: 0.2).combined(with: .opacity))
                            }
                        }
                        .frame(width: geo.size.width, height: geo.size.height * 0.68)
                        Text(model.state.heard)
                            .font(.system(size: geo.size.height * 0.24, weight: .bold))
                            .minimumScaleFactor(0.05)
                            .lineLimit(1)
                            .foregroundColor(.white)
                            .padding(.horizontal, geo.size.width * 0.03)
                            .frame(width: geo.size.width, height: geo.size.height * 0.28)
                            .padding(.bottom, geo.size.height * 0.04)
                    }
                }
                if showHelp { SayTVHelp(unit: unit) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .preferredColorScheme(.dark)
    }
}

/// Help at television size. The donation list is the ONE shared list
/// (shared/SupportHelp.swift → SupportLinks); a TV has no browser, so the
/// addresses are shown to be read, not clicked.
struct SayTVHelp: View {
    let unit: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: unit * 0.018) {
            Text("SayTV Help").font(.system(size: unit * 0.05, weight: .bold))
            Text("Say a word on the Mac and it is drawn here.")
            Text("Shapes: " + SayShape.allCases.map(\.rawValue).joined(separator: ", "))
            Text("Colours: " + SayColor.allCases.map(\.rawValue).joined(separator: ", "))
            Text("Suomeksi: ympyrä, neliö, kolmio, tähti, sydän, timantti, kuusikulmio · punainen, sininen… · tyhjennä")
            Text("Flags / liput: suomi, englanti, ruotsi, saksa, ranska, japani…")
            Text("“clear” empties the screen. Play/Pause closes this help.")
            Text("SUPPORT ESA — free, unpaid work")
                .font(.system(size: unit * 0.022, weight: .bold)).opacity(0.6)
                .padding(.top, unit * 0.02)
            ForEach(SupportLinks.all, id: \.label) { link in
                Text("\(link.label):  \(link.url.replacingOccurrences(of: "https://", with: ""))")
                    .font(.system(size: unit * 0.024))
            }
        }
        .font(.system(size: unit * 0.028))
        .foregroundColor(.white)
        .padding(unit * 0.05)
        .background(RoundedRectangle(cornerRadius: unit * 0.03).fill(Color(white: 0.12)))
    }
}
