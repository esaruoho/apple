// host-listen — live, on-device speech → one JSON line per event on stdout.
//   host-listen [locale] [--device <uid>] [--words "MERLib,Xanadu"]  (names to expect)   ·   host-listen --list  → one JSON line per microphone
//   {"partial":"..."}  while you talk;  {"final":"..."}  after a ~1.2 s pause.
// Part of bin/host (the talk-show loop). Report card: host/host.feature
import Foundation
import Speech
import AVFoundation
import CoreAudio

setvbuf(stdout, nil, _IOLBF, 0)
func emit(_ k: String, _ v: String) {
    if let d = try? JSONSerialization.data(withJSONObject: [k: v]), let s = String(data: d, encoding: .utf8) { print(s) }
}
// ---- microphones: the same ids that screen-audio-record --mic-device takes
func ask<T>(_ id: AudioObjectID, _ sel: AudioObjectPropertySelector, _ start: T) -> T? {
    var at = AudioObjectPropertyAddress(mSelector: sel, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var v = start, n = UInt32(MemoryLayout<T>.size)
    return withUnsafeMutablePointer(to: &v) { AudioObjectGetPropertyData(id, &at, 0, nil, &n, $0) } == noErr ? v : nil
}
func microphones() -> [(id: AudioObjectID, uid: String, name: String)] {
    var at = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var n: UInt32 = 0
    AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &at, 0, nil, &n)
    var ids = [AudioObjectID](repeating: 0, count: Int(n) / MemoryLayout<AudioObjectID>.size)
    AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &at, 0, nil, &n, &ids)
    return ids.compactMap { id in
        var s = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: kAudioDevicePropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
        var c: UInt32 = 0
        AudioObjectGetPropertyDataSize(id, &s, 0, nil, &c)
        guard c > 0, let u = ask(id, kAudioDevicePropertyDeviceUID, "" as CFString), let nm = ask(id, kAudioObjectPropertyName, "" as CFString) else { return nil }
        return (id, u as String, nm as String)
    }
}
let argv = Array(CommandLine.arguments.dropFirst())
if argv.contains("--list") {
    let d = ask(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultInputDevice, AudioObjectID(0))
    for m in microphones() {
        if let j = try? JSONSerialization.data(withJSONObject: ["uid": m.uid, "name": m.name, "default": m.id == d] as [String: Any]), let s = String(data: j, encoding: .utf8) { print(s) }
    }
    exit(0)
}
let wantedMic = argv.firstIndex(of: "--device").flatMap { $0 + 1 < argv.count ? argv[$0 + 1] : nil }
let names = argv.firstIndex(of: "--words").flatMap { $0 + 1 < argv.count ? argv[$0 + 1].split(separator: ",").map(String.init) : nil } ?? []
let locale = Locale(identifier: argv.first.flatMap { $0.hasPrefix("--") ? nil : $0 } ?? "en-US")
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
    r.contextualStrings = names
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

// A named microphone goes through a capture session, which takes any sample rate; the system input through the engine.
final class Ears: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    func captureOutput(_ o: AVCaptureOutput, didOutput b: CMSampleBuffer, from c: AVCaptureConnection) { request?.appendAudioSampleBuffer(b) }
    func open(_ uid: String) -> Bool {
        guard let d = AVCaptureDevice(uniqueID: uid), d.hasMediaType(.audio), let i = try? AVCaptureDeviceInput(device: d), session.canAddInput(i) else { return false }
        let o = AVCaptureAudioDataOutput()
        o.setSampleBufferDelegate(self, queue: DispatchQueue(label: "ears"))
        session.addInput(i); session.addOutput(o); session.startRunning()
        return session.isRunning
    }
}
let ears = Ears()
if let w = wantedMic {
    if !ears.open(w) { emit("error", "that microphone is not here any more"); exit(4) }
} else {
    let input = engine.inputNode
    input.installTap(onBus: 0, bufferSize: 2048, format: input.outputFormat(forBus: 0)) { buf, _ in request?.append(buf) }
    engine.prepare()
    do { try engine.start() } catch { emit("error", "microphone: \(error.localizedDescription)"); exit(3) }
}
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
