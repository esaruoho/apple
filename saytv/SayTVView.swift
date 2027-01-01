// SayTVView — the canvas: one big picture on a dark, softly lit background, with what
// was heard written large underneath. The same views draw on the Mac and on the Apple TV.
// Each region is its own View with narrow inputs (Apple's SwiftUI guidance), so the
// microphone level ticking many times a second redraws only the small badge.
//
// FEATURE-CARD >> features/saytv.feature
import SwiftUI

extension SayColor {
    var color: Color {
        switch self {
        case .white: return Color(white: 0.97)
        case .red: return Color(red: 1.0, green: 0.27, blue: 0.3)
        case .green: return Color(red: 0.2, green: 0.86, blue: 0.45)
        case .blue: return Color(red: 0.25, green: 0.55, blue: 1.0)
        case .yellow: return Color(red: 1.0, green: 0.84, blue: 0.2)
        case .orange: return Color(red: 1.0, green: 0.58, blue: 0.16)
        case .purple: return Color(red: 0.68, green: 0.42, blue: 1.0)
        case .pink: return Color(red: 1.0, green: 0.44, blue: 0.72)
        case .brown: return Color(red: 0.62, green: 0.4, blue: 0.22)
        case .gray: return Color(white: 0.6)
        case .turquoise: return Color(red: 0.2, green: 0.85, blue: 0.85)
        case .black: return Color(white: 0.13)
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
        case .pentagon: return polygon(5, radius: side / 2).offsetBy(dx: 0, dy: side * 0.03)
        case .rectangle:
            return Path(CGRect(x: r.minX - side * 0.22, y: r.minY + side * 0.16, width: side * 1.44, height: side * 0.68))
        case .oval:
            return Path(ellipseIn: CGRect(x: r.minX - side * 0.22, y: r.minY + side * 0.14, width: side * 1.44, height: side * 0.72))
        case .cross:
            let t = side * 0.3
            var p = Path()
            p.addRect(CGRect(x: c.x - t / 2, y: r.minY, width: t, height: side))
            p.addRect(CGRect(x: r.minX, y: c.y - t / 2, width: side, height: t))
            return p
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
    let model: SayTVModel
    var showHelp: Bool = false

    var body: some View {
        GeometryReader { geo in
            let unit = min(geo.size.width, geo.size.height)
            ZStack {
                CanvasBackground(tint: tint, unit: unit)
                if model.state.isEmpty {
                    IdleScreen(unit: unit)
                } else if let deck = model.state.deck {
                    // A set of whiteboards, one at a time. Only the Mac has the files (SayTVDecks.swift).
                    #if os(macOS)
                    DeckLayer(file: model.deckFiles.indices.contains(model.state.slide) ? model.deckFiles[model.state.slide] : nil,
                              name: model.deckTitles.indices.contains(model.state.slide) ? model.deckTitles[model.state.slide] : deck, slide: model.state.slide, slides: model.state.slides, unit: unit, model: model)
                    if let zoom = model.zoom { ZoomLayer(found: zoom, unit: unit, model: model) }
                    if let passage = model.passage { PassageLayer(passage: passage, unit: unit, model: model) }
                    #else
                    Caption(text: deck, size: geo.size)
                    #endif
                } else if let scene = model.state.scene {
                    // The story "This is planet Earth". Only the Mac can play it (SayTVStory.swift).
                    #if os(macOS)
                    StoryLayer(scene: scene, stirs: model.state.stirs)
                    #else
                    Caption(text: model.state.heard, size: geo.size)
                    #endif
                } else {
                    Stage(state: model.state, image: model.image, problem: model.pictureProblem, size: geo.size)
                }
                EarBadge(meter: model.meter, unit: unit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(unit * 0.035)
                TVBadge(names: model.tvNames, unit: unit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(unit * 0.035)
                if let programme = model.programme {
                    HStack(spacing: unit * 0.012) {
                        Image(systemName: "list.number")
                        Text(programme.replacingOccurrences(of: "-", with: " "))
                        Text("\(model.programmeStep + 1) / \(model.programmeSteps)").monospacedDigit().foregroundStyle(Color(red: 1.0, green: 0.89, blue: 0.48))
                    }
                    .font(.system(size: unit * 0.022, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.vertical, unit * 0.01)
                    .padding(.horizontal, unit * 0.02)
                    .background(Capsule().fill(Color.black.opacity(0.6)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(unit * 0.035)
                }
                if showHelp { SayTVHelp(unit: unit) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .preferredColorScheme(.dark)
    }

    /// The light behind the picture takes the picture's colour.
    private var tint: Color {
        if model.state.shape != nil { return model.state.color.color }
        if model.state.flag != nil { return Color(red: 0.3, green: 0.5, blue: 0.9) }
        if model.state.picture != nil { return Color(red: 0.6, green: 0.4, blue: 0.95) }
        return Color(red: 0.32, green: 0.3, blue: 0.75)
    }
}

/// Near-black, with a soft pool of the picture's colour in the middle.
struct CanvasBackground: View {
    let tint: Color
    let unit: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.05, green: 0.05, blue: 0.09), .black],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [tint.opacity(0.30), tint.opacity(0.08), .clear],
                           center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: unit * 0.95)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.6), value: tint)
    }
}

/// The picture on top and, under it, what was heard, as wide as the screen allows.
struct Stage: View {
    let state: SayState
    let image: CGImage?
    let problem: String?
    let size: CGSize

    var body: some View {
        let unit = min(size.width, size.height)
        VStack(spacing: 0) {
            ZStack {
                if let shape = state.shape {
                    ShapePicture(shape: shape, color: state.color.color, second: state.color2?.color, side: unit * 0.54)
                        .id(shape)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                } else if let flag = state.flag {
                    Text(flag)
                        .font(.system(size: unit * 0.5))
                        .shadow(color: .black.opacity(0.5), radius: unit * 0.03, y: unit * 0.015)
                        .id(flag)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                } else if state.picture != nil {
                    GeneratedPicture(image: image, problem: problem, side: unit * 0.6)
                        .transition(.opacity)
                }
            }
            .frame(width: size.width, height: size.height * 0.68)
            Caption(text: state.heard, size: size)
        }
    }
}

struct ShapePicture: View {
    let shape: SayShape
    let color: Color
    var second: Color? = nil          // two colours: left half and right half
    let side: CGFloat

    private var paint: LinearGradient {
        if let second {
            return LinearGradient(stops: [.init(color: color, location: 0), .init(color: color, location: 0.5),
                                          .init(color: second, location: 0.5), .init(color: second, location: 1)],
                                  startPoint: .leading, endPoint: .trailing)
        }
        return LinearGradient(colors: [color.opacity(0.92), color], startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        SayShapePath(shape: shape)
            .fill(paint)
            .overlay(SayShapePath(shape: shape).stroke(Color.white.opacity(0.35), lineWidth: side * 0.008))
            .overlay(
                SayShapePath(shape: shape)
                    .fill(LinearGradient(colors: [.white.opacity(0.28), .clear], startPoint: .topLeading, endPoint: .center))
            )
            .frame(width: side, height: side)
            .shadow(color: color.opacity(0.55), radius: side * 0.12)
            .shadow(color: .black.opacity(0.45), radius: side * 0.03, y: side * 0.025)
    }
}

/// A generated picture, or the wait for it.
struct GeneratedPicture: View {
    let image: CGImage?
    let problem: String?
    let side: CGFloat

    var body: some View {
        if let image {
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFit()
                .frame(width: side, height: side)
                .clipShape(RoundedRectangle(cornerRadius: side * 0.07, style: .continuous))
                .shadow(color: .black.opacity(0.6), radius: side * 0.05, y: side * 0.03)
        } else {
            VStack(spacing: side * 0.06) {
                Image(systemName: problem == nil ? "sparkles" : "exclamationmark.triangle")
                    .font(.system(size: side * 0.3))
                    .symbolEffect(.pulse, isActive: problem == nil)
                    .foregroundStyle(problem == nil ? Color.white.opacity(0.85) : Color.orange)
                Text(problem ?? "drawing…")
                    .font(.system(size: side * 0.06, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: side * 1.4)
            }
        }
    }
}

struct Caption: View {
    let text: String
    let size: CGSize

    var body: some View {
        Text(text)
            .font(.system(size: size.height * 0.22, weight: .heavy, design: .rounded))
            .minimumScaleFactor(0.05)
            .lineLimit(1)
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: size.height * 0.01, y: size.height * 0.006)
            .padding(.horizontal, size.width * 0.04)
            .frame(width: size.width, height: size.height * 0.27)
            .padding(.bottom, size.height * 0.05)
    }
}

/// Nothing said yet: the name, the shapes it knows, and what to say.
struct IdleScreen: View {
    let unit: CGFloat
    private static let ribbon: [(SayShape, SayColor)] = [
        (.circle, .red), (.square, .orange), (.triangle, .yellow), (.star, .green),
        (.heart, .pink), (.diamond, .blue), (.hexagon, .purple),
    ]

    var body: some View {
        VStack(spacing: unit * 0.045) {
            Text("SayTV")
                .font(.system(size: unit * 0.16, weight: .heavy, design: .rounded))
                .foregroundStyle(LinearGradient(colors: [.white, Color(white: 0.72)], startPoint: .top, endPoint: .bottom))
            HStack(spacing: unit * 0.035) {
                ForEach(Self.ribbon, id: \.0) { item in
                    ShapePicture(shape: item.0, color: item.1.color, side: unit * 0.075)
                }
            }
            VStack(spacing: unit * 0.012) {
                Text("Say “circle”, “red star”, “Finland” — or “draw a fox in the snow”")
                Text("Sano “ympyrä”, “punainen tähti”, “Suomi” — tai “piirrä kettu lumessa”")
                    .foregroundStyle(.white.opacity(0.55))
                #if os(macOS)
                Text("Boards: say “boards” and a name, then “next”  ·  Taulut: sano “taulut” ja nimi, sitten “seuraava”")
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(.top, unit * 0.012)
                Text("A story: say “earth”, then “rain”, “lightning”, “drop”…  ·  Tarina: sano “maapallo”, “sade”, “salama”, “pisara”…")
                    .foregroundStyle(Color(red: 1.0, green: 0.89, blue: 0.48).opacity(0.9))
                    .padding(.top, unit * 0.012)
                #endif
            }
            .font(.system(size: unit * 0.03, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.85))
            .multilineTextAlignment(.center)
            .padding(.horizontal, unit * 0.06)
        }
    }
}

/// Top-left: is it hearing me? A dot that swells with your voice, the language it is
/// listening in, and the words as they arrive.
struct EarBadge: View {
    let meter: EarMeter
    let unit: CGFloat

    var body: some View {
        if meter.listening || meter.problem != nil {
            HStack(spacing: unit * 0.014) {
                ZStack {
                    Circle().fill(dot.opacity(0.25))
                        .frame(width: unit * 0.05, height: unit * 0.05)
                        .scaleEffect(0.6 + CGFloat(meter.level) * 0.9)
                    Circle().fill(dot).frame(width: unit * 0.02, height: unit * 0.02)
                }
                .frame(width: unit * 0.05, height: unit * 0.05)
                .animation(.easeOut(duration: 0.12), value: meter.level)
                Text(meter.language == "fi" ? "🇫🇮" : "🇬🇧").font(.system(size: unit * 0.03))
                Text(line)
                    .font(.system(size: unit * 0.026, weight: .medium, design: .rounded))
                    .foregroundStyle(meter.problem == nil ? Color.white.opacity(0.75) : Color.orange)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            .padding(.vertical, unit * 0.012)
            .padding(.leading, unit * 0.012)
            .padding(.trailing, unit * 0.028)
            .background(Capsule().fill(Color.white.opacity(0.08)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            .frame(maxWidth: unit * 1.1, alignment: .leading)
        }
    }

    private var dot: Color { meter.problem == nil ? Color(red: 0.3, green: 0.9, blue: 0.5) : .orange }
    private var line: String {
        if let problem = meter.problem { return problem }
        if !meter.partial.isEmpty { return meter.partial }
        return meter.language == "fi" ? "kuuntelen" : "listening"
    }
}

/// Top-right: the Apple TVs that are drawing the same picture.
struct TVBadge: View {
    let names: [String]
    let unit: CGFloat

    var body: some View {
        if !names.isEmpty {
            Label(names.joined(separator: ", "), systemImage: "tv")
                .font(.system(size: unit * 0.026, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.75))
                .padding(.vertical, unit * 0.014)
                .padding(.horizontal, unit * 0.024)
                .background(Capsule().fill(Color.white.opacity(0.08)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        }
    }
}

/// Help at television size. The donation list is the ONE shared list
/// (shared/SupportHelp.swift → SupportLinks); a TV has no browser, so the
/// addresses are shown to be read, not clicked.
struct SayTVHelp: View {
    let unit: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: unit * 0.018) {
            Text("SayTV Help").font(.system(size: unit * 0.05, weight: .heavy, design: .rounded))
            Text("Say a word on the Mac and it is drawn here.")
            Text("Shapes: " + SayShape.allCases.map(\.rawValue).joined(separator: ", "))
            Text("Colours: " + SayColor.allCases.map(\.rawValue).joined(separator: ", "))
            Text("Suomeksi: ympyrä, neliö, kolmio, tähti, sydän, timantti, kuusikulmio · punainen, sininen… · tyhjennä")
            Text("Flags / liput: suomi, englanti, ruotsi, saksa, ranska, japani…")
            Text("Pictures / kuvat: “draw a fox in the snow” · “piirrä kettu lumessa”")
            Text("“clear” empties the screen. Play/Pause closes this help.")
            Text("SUPPORT ESA — free, unpaid work")
                .font(.system(size: unit * 0.022, weight: .bold)).opacity(0.6)
                .padding(.top, unit * 0.02)
            ForEach(SupportLinks.all, id: \.label) { link in
                Text("\(link.label):  \(link.url.replacingOccurrences(of: "https://", with: ""))")
                    .font(.system(size: unit * 0.024))
            }
        }
        .font(.system(size: unit * 0.028, design: .rounded))
        .foregroundColor(.white)
        .padding(unit * 0.05)
        .background(RoundedRectangle(cornerRadius: unit * 0.04, style: .continuous).fill(Color(white: 0.12).opacity(0.96)))
    }
}

/// The app icon, drawn in code: Apple's rounded square (824 of 1024, see
/// wiki/concepts/macos-app-icon-sizing.md) with a spoken circle and voice bars.
struct SayTVIcon: View {
    let size: CGFloat

    var body: some View {
        let shape = size * 0.8047          // 824 / 1024
        ZStack {
            RoundedRectangle(cornerRadius: shape * 0.2237, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.36, green: 0.3, blue: 0.95), Color(red: 0.86, green: 0.28, blue: 0.72)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            VStack(spacing: shape * 0.075) {
                Circle().fill(.white).frame(width: shape * 0.44, height: shape * 0.44)
                    .shadow(color: .black.opacity(0.22), radius: shape * 0.03, y: shape * 0.02)
                HStack(spacing: shape * 0.045) {
                    ForEach([0.07, 0.13, 0.19, 0.13, 0.07], id: \.self) { h in
                        Capsule().fill(.white.opacity(0.92)).frame(width: shape * 0.045, height: shape * h)
                    }
                }
                .frame(height: shape * 0.19)
            }
        }
        .frame(width: shape, height: shape)
        .frame(width: size, height: size)
    }
}
