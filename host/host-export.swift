// host-export — render "what's left" to one .mp4 with AVFoundation (no ffmpeg).
//   host-export <spec.json> <out.mp4>
// spec: [{"file": "/abs/clip.mp4", "t0": 0, "t1": 0, "keep": [[f0, f1], ...]}, ...]
//   t0/t1 = the clip's range inside the file in seconds; t1 = 0 means "to the end of the file".
//   keep  = kept parts as FRACTIONS of that range (culled words already removed by bin/host).
// Segments are appended in order. Report card: host/host.feature
import Foundation
import AVFoundation

func fail(_ s: String) -> Never { FileHandle.standardError.write((s + "\n").data(using: .utf8)!); exit(1) }
let args = CommandLine.arguments
guard args.count == 3, let data = FileManager.default.contents(atPath: args[1]),
      let spec = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
    fail("usage: host-export <spec.json> <out.mp4>")
}
let out = URL(fileURLWithPath: args[2])
try? FileManager.default.removeItem(at: out)

let comp = AVMutableComposition()
guard let vTrack = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
      let aTrack = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
    fail("cannot make composition tracks")
}
var cursor = CMTime.zero
var transform: CGAffineTransform?
let sem = DispatchSemaphore(value: 0)

Task {
    for seg in spec {
        guard let path = seg["file"] as? String else { continue }
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        guard let dur = try? await asset.load(.duration) else { print("skip (unreadable): \(path)"); continue }
        let t0 = (seg["t0"] as? Double) ?? 0
        var t1 = (seg["t1"] as? Double) ?? 0
        if t1 <= 0 || t1 > dur.seconds { t1 = dur.seconds }
        let span = t1 - t0
        let v = try? await asset.loadTracks(withMediaType: .video).first
        let a = try? await asset.loadTracks(withMediaType: .audio).first
        if transform == nil, let v { transform = try? await v.load(.preferredTransform) }
        // keep_s = exact seconds (from real word times); keep = fractions of the span (estimated)
        let exact = seg["keep_s"] as? [[Double]]
        for k in exact ?? (seg["keep"] as? [[Double]]) ?? [[0, 1]] {
            let s = CMTime(seconds: exact != nil ? t0 + k[0] : t0 + span * k[0], preferredTimescale: 600)
            let e = CMTime(seconds: exact != nil ? min(t1, t0 + k[1]) : t0 + span * k[1], preferredTimescale: 600)
            let r = CMTimeRange(start: s, end: e)
            guard r.duration.seconds > 0.05 else { continue }
            if let v { try? vTrack.insertTimeRange(r, of: v, at: cursor) }
            if let a { try? aTrack.insertTimeRange(r, of: a, at: cursor) }
            cursor = cursor + r.duration
        }
    }
    if let transform { vTrack.preferredTransform = transform }
    guard cursor.seconds > 0, let ex = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else {
        fail("nothing to export")
    }
    do { try await ex.export(to: out, as: .mp4) } catch { fail("export failed: \(error.localizedDescription)") }
    print(String(format: "exported %.1f s → %@", cursor.seconds, out.path))
    sem.signal()
}
sem.wait()
