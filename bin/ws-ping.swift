// ws-ping — measures how fast WindowServer ANSWERS, which is what a HID Stall is.
//
// The 5-min ws-snapshot sampler tracks memory/ports (the build-up). It cannot see a
// stall: on 2026-12-08 the 22:15-22:25 stall left no trace in its rows. A stall is
// WindowServer's main thread not answering, so this asks WindowServer a question
// (CGWindowListCopyWindowInfo = a round-trip to WindowServer) every second and times
// the answer. Normal: a few ms. Wobble: 0.5-10 s. Watchdog kill: 40 s.
//
// Writes ~/Library/Logs/ws-ping.tsv:
//   one row per minute:  time  minute  n  p50_ms  max_ms  slow(>250ms)
//   one row per slow probe immediately: time  SLOW  latency_ms
// A probe that never returns still shows: the next row arrives late, and the
// "gap" column (wall time since previous probe) records it.
// Card: features/ws-ping.feature  Wiki: wiki/concepts/windowserver-watchdog-logout.md
import Foundation
import CoreGraphics

let path = NSString(string: "~/Library/Logs/ws-ping.tsv").expandingTildeInPath
if !FileManager.default.fileExists(atPath: path) {
    FileManager.default.createFile(atPath: path, contents: "time\tkind\tn\tp50_ms\tmax_ms\tslow\tmax_gap_ms\n".data(using: .utf8))
}
let fh = FileHandle(forWritingAtPath: path)!
let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
func emit(_ s: String) { fh.seekToEndOfFile(); fh.write((fmt.string(from: Date()) + "\t" + s + "\n").data(using: .utf8)!) }
func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e6 }

var lats: [Double] = []; var maxGap = 0.0; var slow = 0
var last = now(); var minuteStart = now()
emit("START\t\t\t\t\t")
while true {
    let t0 = now()
    let gap = t0 - last; last = t0
    if gap > maxGap { maxGap = gap }
    _ = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID)
    let ms = now() - t0
    lats.append(ms)
    if ms > 250 { slow += 1; emit("SLOW\t\t\t\(Int(ms))\t\t") }
    if now() - minuteStart >= 60_000 {
        let s = lats.sorted()
        emit("MIN\t\(s.count)\t\(String(format: "%.1f", s[s.count/2]))\t\(Int(s.last!))\t\(slow)\t\(Int(maxGap))")
        lats.removeAll(); slow = 0; maxGap = 0; minuteStart = now()
    }
    usleep(1_000_000)
}
