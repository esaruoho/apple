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
        server.onStatus = { [weak self] s in self?.status = s }
        server.onRequest = { [weak self] raw in
            guard let self else { return SayHTTP.response("{}") }
            var s = self.state
            let (reply, _) = SayHTTP.handle(raw, state: &s)
            if s != self.state { withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { self.state = s } }
            return reply
        }
        server.start()
    }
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
                if let shape = model.state.shape {
                    SayShapePath(shape: shape)
                        .fill(model.state.color.color)
                        .frame(width: unit * 0.62, height: unit * 0.62)
                        .id(shape)
                        .transition(.scale(scale: 0.2).combined(with: .opacity))
                } else {
                    VStack(spacing: unit * 0.03) {
                        Text("SayTV").font(.system(size: unit * 0.09, weight: .bold))
                        Text("Say a shape: " + SayShape.allCases.map(\.rawValue).joined(separator: " · "))
                            .font(.system(size: unit * 0.032))
                        Text(model.status).font(.system(size: unit * 0.022)).opacity(0.5)
                    }
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                }
                VStack {
                    Spacer()
                    Text(model.state.heard.isEmpty ? " " : "“\(model.state.heard)”")
                        .font(.system(size: unit * 0.03))
                        .foregroundColor(.white.opacity(0.45))
                        .padding(.bottom, unit * 0.04)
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
