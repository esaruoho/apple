// host-words — what a clip REALLY says: on-device transcription of its own audio, with word times.
//   host-words <video> [<video> ...]  → one JSON line per file:
//   {"file":…, "text":"…", "words":[["word", start, end], …]}   (seconds from the clip's start)
// Why: the packs' stored transcripts often belong to a different moment than the clip's audio
// (audit 2026-12-19: 3 of 18 sampled clips matched). Report card: host/host.feature
import Foundation
import Speech

setvbuf(stdout, nil, _IOLBF, 0)
var asked = false
SFSpeechRecognizer.requestAuthorization { _ in asked = true }
while !asked { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
guard SFSpeechRecognizer.authorizationStatus() == .authorized,
      let rec = SFSpeechRecognizer(locale: Locale(identifier: "en-US")), rec.supportsOnDeviceRecognition else {
    FileHandle.standardError.write("speech recognition not available/allowed\n".data(using: .utf8)!); exit(2)
}

func transcribe(_ path: String) -> [String: Any] {
    let req = SFSpeechURLRecognitionRequest(url: URL(fileURLWithPath: path))
    req.requiresOnDeviceRecognition = true
    req.shouldReportPartialResults = false
    req.addsPunctuation = true
    let done = DispatchSemaphore(value: 0)
    var out: [String: Any] = ["file": path, "text": "", "words": []]
    let task = rec.recognitionTask(with: req) { res, err in
        if let res, res.isFinal {
            let segs = res.bestTranscription.segments
            out["text"] = res.bestTranscription.formattedString
            out["words"] = segs.map { [$0.substring, $0.timestamp, $0.timestamp + $0.duration] as [Any] }
            done.signal()
        } else if err != nil { done.signal() }
    }
    // Speech delivers results on the main run loop: spin it instead of blocking.
    let limit = Date().addingTimeInterval(120)
    while done.wait(timeout: .now()) == .timedOut {
        if Date() > limit { task.cancel(); break }
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
    return out
}

for path in CommandLine.arguments.dropFirst() {
    let o = transcribe(path)
    if let d = try? JSONSerialization.data(withJSONObject: o) { print(String(data: d, encoding: .utf8)!) }
}
