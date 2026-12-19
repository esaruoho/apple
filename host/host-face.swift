// host-face — is this clip a talking head? Samples 4 frames per video and runs Vision face detection.
//   host-face <video> [<video> ...]   → one JSON line per file: {"file":…, "face":0..1, "area":0..1}
// face = share of sampled frames with a face; area = mean size of the biggest face (frame fraction).
// Used by bin/host to put on-camera clips first ("spitting heads"). Report card: host/host.feature
import Foundation
import AVFoundation
import Vision

setvbuf(stdout, nil, _IOLBF, 0)
let sem = DispatchSemaphore(value: 0)
Task {
    for path in CommandLine.arguments.dropFirst() {
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        var hits = 0, frames = 0, area = 0.0
        if let dur = try? await asset.load(.duration), dur.seconds > 0 {
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 480, height: 480)
            for f in [0.15, 0.4, 0.65, 0.9] {
                guard let img = try? await gen.image(at: CMTime(seconds: dur.seconds * f, preferredTimescale: 600)).image
                else { continue }
                frames += 1
                let req = VNDetectFaceRectanglesRequest()
                try? VNImageRequestHandler(cgImage: img).perform([req])
                if let big = (req.results ?? []).map({ $0.boundingBox.width * $0.boundingBox.height }).max(), big > 0.004 {
                    hits += 1; area += Double(big)
                }
            }
        }
        let face = frames > 0 ? Double(hits) / Double(frames) : 0
        let out: [String: Any] = ["file": path, "face": face, "area": hits > 0 ? area / Double(hits) : 0]
        if let d = try? JSONSerialization.data(withJSONObject: out) { print(String(data: d, encoding: .utf8)!) }
    }
    sem.signal()
}
sem.wait()
