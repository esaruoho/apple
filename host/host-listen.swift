// host-listen — live, on-device speech → one JSON line per event on stdout.
//   {"partial":"..."}  while you talk;  {"final":"..."}  after a ~1.2 s pause.
// Part of bin/host (the talk-show loop). Report card: host/host.feature
import Foundation
import Speech
import AVFoundation

setvbuf(stdout, nil, _IOLBF, 0)
func emit(_ k: String, _ v: String) {
    if let d = try? JSONSerialization.data(withJSONObject: [k: v]), let s = String(data: d, encoding: .utf8) { print(s) }
}
let locale = Locale(identifier: CommandLine.arguments.dropFirst().first ?? "en-US")
guard let rec = SFSpeechRecognizer(locale: locale), rec.supportsOnDeviceRecognition else {
    emit("error", "no on-device recognizer for \(locale.identifier)"); exit(1)
}
let sem = DispatchSemaphore(value: 0)
SFSpeechRecognizer.requestAuthorization { _ in sem.signal() }
sem.wait()
guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
    emit("error", "Speech Recognition not allowed: Privacy & Security ▸ Speech Recognition"); exit(2)
}

let engine = AVAudioEngine()
var request: SFSpeechAudioBufferRecognitionRequest?
var task: SFSpeechRecognitionTask?
var lastText = ""
var lastChange = Date()

func startUtterance() {
    let r = SFSpeechAudioBufferRecognitionRequest()
    r.requiresOnDeviceRecognition = true
    r.shouldReportPartialResults = true
    request = r; lastText = ""
    task = rec.recognitionTask(with: r) { res, _ in
        guard let res else { return }
        let t = res.bestTranscription.formattedString
        DispatchQueue.main.async {
            if t != lastText { lastText = t; lastChange = Date(); emit("partial", t) }
        }
    }
}
func finishUtterance() {
    let t = lastText.trimmingCharacters(in: .whitespaces)
    request?.endAudio(); task?.cancel()
    if !t.isEmpty { emit("final", t) }
    startUtterance()
}

let input = engine.inputNode
input.installTap(onBus: 0, bufferSize: 2048, format: input.outputFormat(forBus: 0)) { buf, _ in request?.append(buf) }
engine.prepare()
do { try engine.start() } catch { emit("error", "microphone: \(error.localizedDescription)"); exit(3) }
startUtterance()
emit("ready", locale.identifier)
// A pause of 1.2 s closes the utterance; also cap one at 50 s (Speech's per-request limit is ~1 min).
var started = Date()
Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in
    if !lastText.isEmpty && (Date().timeIntervalSince(lastChange) > 1.2 || Date().timeIntervalSince(started) > 50) {
        finishUtterance(); started = Date()
    } else if lastText.isEmpty { started = Date() }
}
RunLoop.main.run()
