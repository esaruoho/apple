// SayTVCore — the pure logic of SayTV: spoken words → what the TV shows.
// No UI, no network: compiled into the tvOS app, the Mac preview and the tests.
//
// FEATURE-CARD >> features/saytv.feature
import Foundation

enum SayShape: String, CaseIterable {
    case circle, square, triangle, star, heart, diamond, hexagon

    /// Other words people say for the same shape.
    static let synonyms: [String: SayShape] = [
        "circle": .circle, "circles": .circle, "ring": .circle, "dot": .circle, "ball": .circle,
        "square": .square, "squares": .square, "box": .square,
        "triangle": .triangle, "triangles": .triangle,
        "star": .star, "stars": .star,
        "heart": .heart, "hearts": .heart,
        "diamond": .diamond, "diamonds": .diamond,
        "hexagon": .hexagon, "hexagons": .hexagon,
    ]
}

enum SayColor: String, CaseIterable {
    case white, red, green, blue, yellow, orange, purple, pink
}

struct SayState: Equatable {
    var shape: SayShape? = nil
    var color: SayColor = .white
    /// The last text that changed something (shown small on screen).
    var heard: String = ""

    static let clearWords: Set<String> = ["clear", "nothing", "blank", "empty", "off"]

    /// Apply spoken text. The LAST shape, colour or clear word wins, so a growing
    /// partial transcript ("circle" → "circle no square") lands on the newest word.
    /// Returns true when the picture changed.
    @discardableResult
    mutating func apply(_ text: String) -> Bool {
        let words = text.lowercased()
            .components(separatedBy: CharacterSet.letters.inverted)
            .filter { !$0.isEmpty }
        var next = self
        var understood = false
        for w in words {
            if let s = SayShape.synonyms[w] { next.shape = s; understood = true }
            else if let c = SayColor(rawValue: w) { next.color = c; understood = true }
            else if SayState.clearWords.contains(w) { next.shape = nil; understood = true }
        }
        guard understood else { return false }
        next.heard = words.joined(separator: " ")
        let changed = next.shape != shape || next.color != color
        self = next
        return changed
    }

    var json: String {
        let s = shape.map { "\"\($0.rawValue)\"" } ?? "null"
        let h = heard.replacingOccurrences(of: "\"", with: "")
        return "{\"shape\":\(s),\"color\":\"\(color.rawValue)\",\"heard\":\"\(h)\"}"
    }
}

/// The tiny HTTP surface: GET /say?text=red%20circle · GET /state
enum SayHTTP {
    struct Request: Equatable { var path: String; var query: [String: String] }

    static func parse(_ raw: String) -> Request? {
        guard let line = raw.components(separatedBy: "\r\n").first ?? raw.components(separatedBy: "\n").first
        else { return nil }
        let parts = line.split(separator: " ")
        guard parts.count >= 2, parts[0] == "GET" || parts[0] == "POST" else { return nil }
        let target = String(parts[1])
        let pq = target.split(separator: "?", maxSplits: 1).map(String.init)
        var query: [String: String] = [:]
        if pq.count == 2 {
            for pair in pq[1].split(separator: "&") {
                let kv = pair.split(separator: "=", maxSplits: 1).map(String.init)
                let v = (kv.count == 2 ? kv[1] : "").replacingOccurrences(of: "+", with: " ")
                query[kv[0]] = v.removingPercentEncoding ?? v
            }
        }
        return Request(path: pq.first ?? "/", query: query)
    }

    static func response(_ body: String, status: String = "200 OK") -> String {
        "HTTP/1.1 \(status)\r\nContent-Type: application/json\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)"
    }

    /// Route a request against the state. Returns (response, picture changed).
    static func handle(_ raw: String, state: inout SayState) -> (String, Bool) {
        guard let req = parse(raw) else { return (response("{\"error\":\"bad request\"}", status: "400 Bad Request"), false) }
        switch req.path {
        case "/say":
            let changed = state.apply(req.query["text"] ?? "")
            return (response(state.json), changed)
        case "/state", "/":
            return (response(state.json), false)
        default:
            return (response("{\"error\":\"not found\"}", status: "404 Not Found"), false)
        }
    }
}
