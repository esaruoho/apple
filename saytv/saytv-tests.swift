// Headless tests for SayTVCore. build.sh runs these first and refuses to build on failure.
import Foundation

var failures = 0
func check(_ cond: Bool, _ name: String) {
    if cond { print("  ok   \(name)") } else { print("  FAIL \(name)"); failures += 1 }
}

@main struct SayTVTests {
    static func main() {
        var s = SayState()
        check(s.apply("a circle") && s.shape == .circle, "\"a circle\" shows a circle")
        check(!s.apply("a circle"), "same word again changes nothing")
        check(s.apply("Circle no square") && s.shape == .square, "last shape word wins")
        check(s.apply("red") && s.color == .red && s.shape == .square, "colour alone keeps the shape")
        check(s.apply("blue star") && s.shape == .star && s.color == .blue, "colour + shape together")
        check(!s.apply("what a lovely day") && s.shape == .star, "unknown words are ignored")
        check(s.heard == "blue star", "heard keeps the last understood text")
        check(s.apply("clear") && s.shape == nil, "clear empties the screen")
        check(s.apply("ring") && s.shape == .circle, "synonym: ring = circle")
        check(s.apply("Triangle.") && s.shape == .triangle, "punctuation and capitals are fine")
        check(!s.apply("circular") && s.shape == .triangle, "no partial-word matches")

        let r = SayHTTP.parse("GET /say?text=red%20circle HTTP/1.1\r\nHost: tv\r\n\r\n")
        check(r?.path == "/say" && r?.query["text"] == "red circle", "HTTP: percent-decoded query")
        check(SayHTTP.parse("GET /say?text=green+heart HTTP/1.1\r\n\r\n")?.query["text"] == "green heart", "HTTP: + is a space")
        check(SayHTTP.parse("garbage") == nil, "HTTP: garbage is rejected")

        var t = SayState()
        let (resp, changed) = SayHTTP.handle("GET /say?text=circle HTTP/1.1\r\n\r\n", state: &t)
        check(changed && t.shape == .circle && resp.hasPrefix("HTTP/1.1 200") && resp.contains("\"shape\":\"circle\""), "HTTP: /say draws and answers JSON")
        let (st, ch2) = SayHTTP.handle("GET /state HTTP/1.1\r\n\r\n", state: &t)
        check(!ch2 && st.contains("\"shape\":\"circle\""), "HTTP: /state reads without changing")
        check(SayHTTP.handle("GET /nope HTTP/1.1\r\n\r\n", state: &t).0.hasPrefix("HTTP/1.1 404"), "HTTP: unknown path is 404")
        check(SayState().json.contains("\"shape\":null"), "JSON: empty screen is null")

        print(failures == 0 ? "all passed" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
