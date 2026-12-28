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
        // Finnish
        "ympyrä": .circle, "ympyrän": .circle, "pallo": .circle, "rengas": .circle,
        "neliö": .square, "neliön": .square, "laatikko": .square,
        "kolmio": .triangle, "kolmion": .triangle,
        "tähti": .star, "tähden": .star,
        "sydän": .heart, "sydämen": .heart,
        "timantti": .diamond, "timantin": .diamond, "salmiakki": .diamond,
        "kuusikulmio": .hexagon, "kuusikulmion": .hexagon,
    ]
}

enum SayColor: String, CaseIterable {
    case white, red, green, blue, yellow, orange, purple, pink

    static let words: [String: SayColor] = {
        var w = Dictionary(uniqueKeysWithValues: allCases.map { ($0.rawValue, $0) })
        // Finnish
        w.merge(["valkoinen": .white, "punainen": .red, "vihreä": .green, "sininen": .blue,
                 "keltainen": .yellow, "oranssi": .orange, "violetti": .purple, "liila": .purple,
                 "pinkki": .pink, "vaaleanpunainen": .pink]) { a, _ in a }
        return w
    }()
}

/// Country and language names → flag. Saying "suomi" or "englanti" shows the flag
/// (and, on the Mac, also switches the listening language).
enum SayFlag {
    static let words: [String: String] = [
        "suomi": "🇫🇮", "finnish": "🇫🇮", "finland": "🇫🇮", "suomeksi": "🇫🇮", "suomea": "🇫🇮", "suomen": "🇫🇮",
        "englanti": "🇬🇧", "english": "🇬🇧", "england": "🇬🇧", "englanniksi": "🇬🇧", "englantia": "🇬🇧", "britannia": "🇬🇧", "britain": "🇬🇧",
        "ruotsi": "🇸🇪", "sweden": "🇸🇪", "swedish": "🇸🇪",
        "norja": "🇳🇴", "norway": "🇳🇴", "tanska": "🇩🇰", "denmark": "🇩🇰",
        "viro": "🇪🇪", "estonia": "🇪🇪", "islanti": "🇮🇸", "iceland": "🇮🇸",
        "saksa": "🇩🇪", "germany": "🇩🇪", "german": "🇩🇪",
        "ranska": "🇫🇷", "france": "🇫🇷", "french": "🇫🇷",
        "italia": "🇮🇹", "italy": "🇮🇹", "espanja": "🇪🇸", "spain": "🇪🇸",
        "japani": "🇯🇵", "japan": "🇯🇵", "amerikka": "🇺🇸", "america": "🇺🇸", "yhdysvallat": "🇺🇸",
    ]
}

struct SayState: Equatable {
    var shape: SayShape? = nil
    /// A flag emoji shown instead of a shape, or nil.
    var flag: String? = nil
    var color: SayColor = .white
    /// The last text that changed something (shown small on screen).
    var heard: String = ""

    static let clearWords: Set<String> = ["clear", "nothing", "blank", "empty", "off",
                                           "tyhjä", "tyhjennä", "pois", "tyhjää"]

    /// Apply spoken text. The LAST shape, colour or clear word wins, so a growing
    /// partial transcript ("circle" → "circle no square") lands on the newest word.
    /// Returns true when the picture changed.
    @discardableResult
    mutating func apply(_ text: String) -> Bool {
        let words = SayState.words(text)
        var next = self
        var understood = false
        for w in words {
            if let s = SayShape.synonyms[w] { next.shape = s; next.flag = nil; understood = true }
            else if let f = SayFlag.words[w] { next.flag = f; next.shape = nil; understood = true }
            else if let c = SayColor.words[w] { next.color = c; understood = true }
            else if SayState.clearWords.contains(w) { next.shape = nil; next.flag = nil; understood = true }
        }
        guard understood else { return false }
        next.heard = words.joined(separator: " ")
        let changed = next.shape != shape || next.color != color || next.flag != flag
        self = next
        return changed
    }

    static func words(_ text: String) -> [String] {
        text.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
    }

    /// Only the words that mean something, in order. Two recognisers (English + Finnish)
    /// listen at once and each keeps re-sending its whole growing transcript; a listener
    /// applies a transcript only when THIS list changed, so one language's old words
    /// cannot overwrite what the other language just heard.
    static func understood(_ text: String) -> [String] {
        words(text).filter { SayShape.synonyms[$0] != nil || SayColor.words[$0] != nil || SayFlag.words[$0] != nil || clearWords.contains($0) }
    }

    /// "finnish" / "suomi" → "fi"; "english" / "englanti" → "en". The last one said wins.
    static func languageSwitch(_ text: String) -> String? {
        let map = ["finnish": "fi", "finish": "fi", "suomi": "fi",   // the English ear writes "Finnish" as "finish"
                   "suomeksi": "fi", "suomea": "fi",
                   "english": "en", "englanti": "en", "englanniksi": "en", "englantia": "en"]
        return words(text).compactMap { map[$0] }.last
    }

    /// This picture as a /set request path, for copying it to another SayTV.
    var setPath: String {
        var c = URLComponents()
        c.path = "/set"
        c.queryItems = [URLQueryItem(name: "shape", value: shape?.rawValue ?? ""),
                        URLQueryItem(name: "color", value: color.rawValue),
                        URLQueryItem(name: "flag", value: flag ?? ""),
                        URLQueryItem(name: "heard", value: heard)]
        return c.string ?? "/set"
    }

    var json: String {
        let s = shape.map { "\"\($0.rawValue)\"" } ?? "null"
        let h = heard.replacingOccurrences(of: "\"", with: "")
        let f = flag.map { "\"\($0)\"" } ?? "null"
        return "{\"shape\":\(s),\"color\":\"\(color.rawValue)\",\"flag\":\(f),\"heard\":\"\(h)\"}"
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
        case "/set":
            // Exact copy of another SayTV's picture (the Mac app sends this to the TV app).
            var next = state
            next.shape = req.query["shape"].flatMap { SayShape(rawValue: $0) }
            next.color = req.query["color"].flatMap { SayColor(rawValue: $0) } ?? .white
            next.flag = req.query["flag"].flatMap { $0.isEmpty ? nil : $0 }
            next.heard = req.query["heard"] ?? ""
            let changed = next != state
            state = next
            return (response(state.json), changed)
        case "/state", "/":
            return (response(state.json), false)
        default:
            return (response("{\"error\":\"not found\"}", status: "404 Not Found"), false)
        }
    }
}
