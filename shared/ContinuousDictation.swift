// ContinuousDictation — always-on, on-device speech for apps you talk to (not dictate into).
//
// shared/Dictation.swift is push-to-talk: one request, start, stop. An app that listens all
// the time needs three things that one cannot give:
//
//   1. NO DEAF GAPS. The microphone engine runs the whole time. Only the recognition request
//      is swapped, one per utterance, and the new one is in place before the old one ends.
//   2. SEVERAL LANGUAGES. macOS runs ONE on-device recognition at a time, system-wide (a
//      second one is silenced, even from another process), so two languages cannot listen at
//      once. Instead the audio of each utterance is kept. When the active language does not
//      understand it, the SAME audio is replayed through the next language. If that one
//      understands, it becomes the active language. Nothing has to be said twice.
//   3. SURVIVE DEVICE CHANGES. AirPlay, headphones or a new default input change the input
//      format; the engine is rebuilt on AVAudioEngineConfigurationChange. (Reusing an engine
//      with a stale format throws an Objective-C exception Swift cannot catch.)
//
// The client decides what "understood" means: onUtterance returns true or false.
// Everything is delivered on the main queue. Apple Speech + AVFoundation only.
//
// FEATURE-CARD >> features/saytv.feature
#if os(macOS)
import Foundation
import Speech
import AVFoundation

final class ContinuousDictation: NSObject {
    /// Live transcript of the utterance in progress: (text, language code).
    var onPartial: ((String, String) -> Void)?
    /// A finished utterance: (text, language code). Return true when it meant something.
    /// False sends the same audio through the other languages. Text may be empty (sound was
    /// heard, the active language made nothing of it).
    var onUtterance: ((String, String) -> Bool)?
    /// The active language changed (by setLanguage, or because a replay understood).
    var onLanguage: ((String) -> Void)?
    /// Microphone level 0…1, a few times a second.
    var onLevel: ((Float) -> Void)?
    /// Plain-language state: nil = listening, otherwise what is wrong.
    var onProblem: ((String?) -> Void)?
    /// How long the words may stand still before the sentence counts as ended (default 0.6 s).
    /// Return more for text that is clearly unfinished.
    var patience: ((String) -> TimeInterval)?
    /// One line per thing that happened ("en heard “…”", "replay fi 0.8 s → “…”"), for a log.
    var onEvent: ((String) -> Void)?
    /// Words to bias every recogniser towards.
    var vocabulary: [String] = []

    private(set) var active: String
    private let recognizers: [(code: String, recognizer: SFSpeechRecognizer)]

    // Audio thread ↔ main thread, all under `lock`.
    private let lock = NSLock()
    private var liveRequest: SFSpeechAudioBufferRecognitionRequest?
    private var kept: [AVAudioPCMBuffer] = []          // audio of the utterance in progress
    private var keptFrames: AVAudioFrameCount = 0
    private var loudFrames: AVAudioFrameCount = 0      // how much of it was speech-loud
    private var lastLoud = Date.distantPast
    private var emptyStreak = 0                        // sounds in a row that no language found words in
    private var firstLoud: Date? = nil                 // when speech began in this utterance
    private var noiseFloor: Float = 0.003
    private var levelTick = 0

    // Main thread only.
    private var engine = AVAudioEngine()
    private var sampleRate: Double = 48_000
    private var generation = 0                         // bumps whenever the task changes
    private var liveTask: SFSpeechRecognitionTask?
    private var replayTask: SFSpeechRecognitionTask?
    private var replaying = false
    private var liveText = ""
    private var lastChange = Date()
    private var liveStarted = Date()
    private var errorStreak = 0
    private var timer: Timer?
    private var running = false

    /// `locales`: [("en", "en-US"), ("fi", "fi-FI")]. The first one that exists starts active
    /// unless `active` names another.
    init(locales: [(code: String, locale: String)], active: String? = nil) {
        recognizers = locales.compactMap { item in
            SFSpeechRecognizer(locale: Locale(identifier: item.locale)).map { (item.code, $0) }
        }
        let codes = recognizers.map(\.code)
        self.active = active.flatMap { codes.contains($0) ? $0 : nil } ?? codes.first ?? ""
        super.init()
    }

    // MARK: start / language

    /// Ask for Speech + Microphone permission (once), then listen until the app quits.
    func start() {
        guard !recognizers.isEmpty else { onProblem?("No speech recogniser on this Mac."); return }
        SFSpeechRecognizer.requestAuthorization { [weak self] auth in
            DispatchQueue.main.async {
                guard let self else { return }
                guard auth == .authorized else {
                    self.onProblem?("Speech Recognition is not allowed: System Settings ▸ Privacy & Security ▸ Speech Recognition.")
                    return
                }
                AVCaptureDevice.requestAccess(for: .audio) { ok in
                    DispatchQueue.main.async {
                        guard ok else {
                            self.onProblem?("Microphone is not allowed: System Settings ▸ Privacy & Security ▸ Microphone.")
                            return
                        }
                        self.running = true
                        self.startEngine()
                        self.timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
                    }
                }
            }
        }
    }

    func setLanguage(_ code: String) {
        guard code != active, recognizers.contains(where: { $0.code == code }) else { return }
        active = code
        onLanguage?(code)
        if running, !replaying { startLive(prefill: false) }
    }

    // MARK: microphone

    private func startEngine() {
        NotificationCenter.default.removeObserver(self, name: .AVAudioEngineConfigurationChange, object: nil)
        engine.stop()
        engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            onProblem?("No working microphone right now.")
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.startEngine() }
            return
        }
        sampleRate = format.sampleRate
        lock.lock(); kept = []; keptFrames = 0; loudFrames = 0; firstLoud = nil; lock.unlock()
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in self?.ingest(buffer) }
        engine.prepare()
        do { try engine.start() } catch {
            onProblem?("Could not start the microphone: \(error.localizedDescription)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.startEngine() }
            return
        }
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            self?.startEngine()                    // devices changed: fresh engine, fresh format
        }
        replaying = false
        startLive(prefill: false)
    }

    /// Audio thread: keep a copy, feed the live request, measure loudness.
    private func ingest(_ buffer: AVAudioPCMBuffer) {
        guard let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength),
              let src = buffer.floatChannelData, let dst = copy.floatChannelData else { return }
        copy.frameLength = buffer.frameLength
        let n = Int(buffer.frameLength)
        for ch in 0..<Int(buffer.format.channelCount) { memcpy(dst[ch], src[ch], n * MemoryLayout<Float>.size) }
        var sum: Float = 0
        for i in 0..<n { sum += src[0][i] * src[0][i] }
        let rms = n > 0 ? (sum / Float(n)).squareRoot() : 0

        lock.lock()
        if rms < noiseFloor * 2 { noiseFloor = noiseFloor * 0.995 + rms * 0.005 }
        let loud = rms > max(0.02, noiseFloor * 4)
        if loud {
            loudFrames += copy.frameLength
            lastLoud = Date()
            if firstLoud == nil, Double(loudFrames) / sampleRate >= 0.15 { firstLoud = lastLoud }
        }
        kept.append(copy); keptFrames += copy.frameLength
        // No speech yet: keep only a short run-up, so the first syllable is never cut off.
        let limit = AVAudioFrameCount(sampleRate * (loudFrames == 0 ? 0.7 : 12))
        while keptFrames > limit, let first = kept.first {
            keptFrames -= first.frameLength; kept.removeFirst()
        }
        liveRequest?.append(copy)
        levelTick += 1
        let report = levelTick % 4 == 0
        lock.unlock()
        if report {
            let level = min(1, max(0, (20 * log10(max(rms, 0.000_01)) + 55) / 45))   // about −55 dB…−10 dB → 0…1
            DispatchQueue.main.async { [weak self] in self?.onLevel?(level) }
        }
    }

    // MARK: recognition

    private func recognizer(_ code: String) -> SFSpeechRecognizer? {
        recognizers.first { $0.code == code }?.recognizer
    }

    private func makeRequest(_ recognizer: SFSpeechRecognizer) -> SFSpeechAudioBufferRecognitionRequest {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
        request.contextualStrings = vocabulary
        return request
    }

    /// Swap in a fresh live request. `prefill` first feeds it the audio kept so far
    /// (what was said while a replay was running).
    private func startLive(prefill: Bool) {
        guard let recognizer = recognizer(active) else { return }
        generation += 1
        let gen = generation
        liveTask?.cancel()
        let request = makeRequest(recognizer)
        lock.lock()
        if prefill { kept.forEach { request.append($0) } }
        liveRequest = request
        lock.unlock()
        liveText = ""
        liveStarted = Date()
        lastChange = Date()
        liveTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let final = result?.isFinal ?? false
            DispatchQueue.main.async {
                guard let self, gen == self.generation, !self.replaying else { return }
                if let text {
                    self.errorStreak = 0
                    self.onProblem?(nil)
                    if text != self.liveText {
                        self.liveText = text
                        self.lastChange = Date()
                        self.onPartial?(text, self.active)
                    }
                    if final { self.endUtterance() }
                } else if error != nil {
                    // "no speech" and friends: start again, a little slower if it keeps failing.
                    self.errorStreak += 1
                    // The new request is first fed what the microphone kept meanwhile, so
                    // nothing said during the wait is lost.
                    let wait = self.errorStreak > 4 ? 1.0 : 0.2
                    DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
                        if gen == self.generation, !self.replaying { self.startLive(prefill: true) }
                    }
                }
            }
        }
        if errorStreak == 0 { onProblem?(nil) }
    }

    /// Ten times a second: has the utterance ended?
    private func tick() {
        guard running, !replaying else { return }
        let now = Date()
        lock.lock()
        let began = firstLoud
        let quietFor = now.timeIntervalSince(lastLoud)
        lock.unlock()
        if !liveText.isEmpty {
            // Words stopped arriving: that is the end, however noisy the room is.
            if now.timeIntervalSince(lastChange) > (patience?(liveText) ?? 0.6) { endUtterance() }
            else if now.timeIntervalSince(liveStarted) > 40 { endUtterance() }
        } else if let began {
            // Sound, and this language has no words for it yet. Wait for a pause before
            // handing it to the other language: cutting in mid-sentence loses the words.
            if quietFor > 0.7 || now.timeIntervalSince(began) > 6.0 { endUtterance() }
        } else if now.timeIntervalSince(liveStarted) > 45 {
            startLive(prefill: true)               // Speech caps a request at about a minute
        }
    }

    private func endUtterance() {
        let text = liveText
        liveText = ""
        lock.lock()
        let audio = kept
        let seconds = Double(keptFrames) / sampleRate
        let spoke = firstLoud != nil
        kept = []; keptFrames = 0; loudFrames = 0; firstLoud = nil
        lock.unlock()
        let understood = onUtterance?(text, active) ?? true
        onEvent?("\(active) heard “\(text)” (\(String(format: "%.1f", seconds)) s of sound) → \(understood ? "understood" : "not understood")")
        let others = recognizers.map(\.code).filter { $0 != active }
        if !text.isEmpty { emptyStreak = 0 }
        // A room that hums or plays music is sound without words: after two such, stop
        // asking the other language about it until words are heard again.
        if !understood, spoke, seconds >= 0.3, !others.isEmpty, text.isEmpty ? emptyStreak < 2 : true {
            if text.isEmpty { emptyStreak += 1 }
            replay(audio, in: others, attempt: 1)
        } else {
            startLive(prefill: true)               // whatever was said meanwhile goes in first
        }
    }

    /// Run kept audio through the other languages, one after another, until one understands.
    private func replay(_ audio: [AVAudioPCMBuffer], in languages: [String], attempt: Int) {
        guard let code = languages.first, let recognizer = recognizer(code) else {
            let gen = generation
            whenEnded(replayTask) { [weak self] in       // no language understood: back to listening
                guard let self, gen == self.generation else { return }
                self.replaying = false
                self.startLive(prefill: true)
            }
            return
        }
        replaying = true
        generation += 1
        let gen = generation
        liveTask?.cancel()
        lock.lock(); liveRequest = nil; lock.unlock()   // the microphone keeps filling `kept`
        // The live recognition must be gone before another may start (one at a time):
        // started while the old one is still closing, the replay is refused and comes back empty.
        whenEnded(liveTask) { [weak self] in
            guard let self, gen == self.generation else { return }
            self.runReplay(audio, code: code, recognizer: recognizer, languages: languages, attempt: attempt, gen: gen)
        }
    }

    /// Run `then` once `task` has really finished closing (checked every 30 ms, at most 0.8 s).
    private func whenEnded(_ task: SFSpeechRecognitionTask?, tries: Int = 0, then: @escaping () -> Void) {
        guard let task, task.state != .completed, tries < 27 else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: then)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { [weak self] in
            self?.whenEnded(task, tries: tries + 1, then: then)
        }
    }

    private func runReplay(_ audio: [AVAudioPCMBuffer], code: String, recognizer: SFSpeechRecognizer,
                           languages: [String], attempt: Int, gen: Int) {

        let request = makeRequest(recognizer)
        audio.forEach { request.append($0) }
        request.endAudio()
        let began = Date()
        var heard = ""
        var lastHeard = Date()
        var done = false
        var watch: Timer?
        let finish: (String) -> Void = { [weak self] why in
            guard let self, !done, gen == self.generation else { watch?.invalidate(); return }
            done = true
            watch?.invalidate()
            self.replayTask?.cancel()
            let ok = !heard.isEmpty && (self.onUtterance?(heard, code) ?? false)
            self.onEvent?("replay \(code) \(String(format: "%.1f", Date().timeIntervalSince(began))) s (\(why)) → “\(heard)” → \(ok ? "understood, now listening in \(code)" : "not understood")")
            if !heard.isEmpty { self.emptyStreak = 0 }
            if ok {
                self.active = code
                self.onLanguage?(code)
                let ended = self.replayTask
                self.whenEnded(ended) { [weak self] in
                    guard let self, gen == self.generation else { return }
                    self.replaying = false
                    self.startLive(prefill: true)
                }
            } else if heard.isEmpty, why == "ended", attempt == 1 {
                self.replay(audio, in: languages, attempt: 2)        // refused at once: try again
            } else {
                self.replay(audio, in: Array(languages.dropFirst()), attempt: 1)
            }
        }
        replayTask = recognizer.recognitionTask(with: request) { result, error in
            let text = result?.bestTranscription.formattedString
            let final = result?.isFinal ?? false
            DispatchQueue.main.async {
                if let text, text != heard { heard = text; lastHeard = Date() }
                if final { finish("final") } else if error != nil { finish("ended") }
            }
        }
        // All the audio is already there, so the words arrive faster than they were spoken.
        // Do not wait for the recogniser to declare itself finished: once the text has stopped
        // growing, that is the answer.
        watch = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            let now = Date()
            if !heard.isEmpty, now.timeIntervalSince(lastHeard) > 0.45 { finish("settled") }
            else if heard.isEmpty, now.timeIntervalSince(began) > 1.8 { finish("nothing") }
            else if now.timeIntervalSince(began) > 4 { finish("timeout") }
        }
    }
}
#endif
