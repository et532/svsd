import Foundation
import AVFoundation
import Speech
import Observation

protocol SpeechRecognizer: AnyObject {
    func authorize() async -> Bool
    /// Each value is the whole dictation so far.
    @MainActor func start(contextualStrings: [String]) async throws -> AsyncThrowingStream<String, Error>
    var level: Float { get }
    func stop()
}

final class AppleSpeechRecognizer: SpeechRecognizer {
    private let engine = AVAudioEngine()
    private var dictation: Dictation?
    private var stops = 0 // a stop during setup means the mic must not open at all
    private(set) var level: Float = 0

    func authorize() async -> Bool {
        let speech = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) } }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    func start(contextualStrings: [String]) async throws -> AsyncThrowingStream<String, Error> {
        let asked = stops
        let run = try await Dictation(names: contextualStrings)
        guard asked == stops else { run.finish(); throw CancellationError() }
        stop() // never two taps on one engine
        dictation = run
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let node = engine.inputNode
            node.installTap(onBus: 0, bufferSize: 1024, format: node.outputFormat(forBus: 0)) { @Sendable [weak self] buf, _ in // runs on the audio thread, never the main actor
                run.feed(buf)
                guard let ch = buf.floatChannelData?[0] else { return }
                let n = Int(buf.frameLength)
                var sum: Float = 0
                for i in 0..<n { sum += ch[i] * ch[i] }
                self?.level = min(1, (n > 0 ? (sum / Float(n)).squareRoot() : 0) * 8)
            }
            engine.prepare()
            try engine.start()
        } catch { stop(); throw error }
        return run.texts { [weak self, weak run] in
            DispatchQueue.main.async { if let run, self?.dictation === run { self?.stop() } }
        }
    }

    func stop() {
        stops += 1
        guard let run = dictation else { return }
        dictation = nil
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        run.finish()
        level = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

final class ScriptedRecognizer: SpeechRecognizer {
    private let words: [String]
    private let delay: Duration
    private let allowed: Bool
    private var stopped = false
    private(set) var level: Float = 0

    init(script: String, wordDelay: Duration = .milliseconds(150), allowed: Bool = true) {
        words = script.split(separator: " ").map(String.init)
        delay = wordDelay
        self.allowed = allowed
    }

    func authorize() async -> Bool { allowed }

    func start(contextualStrings: [String]) throws -> AsyncThrowingStream<String, Error> {
        stopped = false
        return AsyncThrowingStream { cont in
            let job = Task { [weak self] in
                for i in words.indices {
                    try? await Task.sleep(for: delay)
                    guard let self, !self.stopped, !Task.isCancelled else { break }
                    self.level = 0.5 + 0.5 * Float(sin(Double(i)))
                    cont.yield(words[0...i].joined(separator: " "))
                }
                cont.finish()
            }
            cont.onTermination = { _ in job.cancel() }
        }
    }

    func stop() { stopped = true; level = 0 }
}

enum Speech {
    static func make() -> SpeechRecognizer {
        if let s = UserDefaults.standard.string(forKey: "PeeplVoiceScript") { return ScriptedRecognizer(script: s) }
        if UserDefaults.standard.bool(forKey: "PeeplVoiceDenied") { return ScriptedRecognizer(script: "", allowed: false) } // UI tests
        return AppleSpeechRecognizer()
    }
}

@MainActor @Observable final class VoiceSession {
    enum State: Equatable { case idle, recording, review }
    private(set) var state: State = .idle
    var text = ""
    private(set) var message: String?
    var fixed: [(heard: String, meant: String)] = []
    @ObservationIgnored let recognizer: SpeechRecognizer
    @ObservationIgnored private var job: Task<Void, Never>?
    @ObservationIgnored private var grace: Task<Void, Never>?
    @ObservationIgnored private var runs = 0 // bumped by reset, so a start still being set up gives up
    @ObservationIgnored private var starting = false
    @ObservationIgnored private var before = "" // what the field held when this recording began
    @ObservationIgnored private let finalWait: Duration

    // shortcut: a fixed wait for the last words; lengthen it if a slow (server) recognizer still loses them
    init(recognizer: SpeechRecognizer = Speech.make(), finalWait: Duration = .seconds(2)) {
        self.recognizer = recognizer
        self.finalWait = finalWait
    }

    /// `after`: what is already in the field, read once the mic is open (it can be typed in meanwhile). Talking adds to it.
    func start(names: [String], after: @autoclosure () -> String = "") async {
        guard !starting, state != .recording else { return } // setting up takes a moment: a second tap must not open a second mic
        starting = true
        let stream = await open(names: names)
        starting = false
        guard let stream else { return }
        let before = after().trimmingCharacters(in: .whitespacesAndNewlines)
        self.before = before
        let kept = before.isEmpty ? [] : fixed
        text = before; fixed = kept
        state = .recording
        grace?.cancel(); grace = nil
        let task = Task { [weak self] in
            do {
                // an empty last result must not wipe the words already shown
                for try await words in stream where !words.isEmpty {
                    let r = NameFixes.applyFixes(words)
                    self?.text = before.isEmpty ? r.text : before + " " + r.text; self?.fixed = kept + r.fixed
                }
                self?.finish()
            } catch { self?.fail() }
        }
        job = task
        await task.value
    }

    /// Permission, then the mic. nil: refused, broken, or the screen closed meanwhile.
    private func open(names: [String]) async -> AsyncThrowingStream<String, Error>? {
        message = nil
        let run = runs
        let allowed = await recognizer.authorize()
        guard run == runs else { return nil }
        guard allowed else {
            message = "Microphone or speech access is off. Allow it in Settings, or type."
            state = .idle
            return nil
        }
        do {
            let stream = try await recognizer.start(contextualStrings: Array(names.prefix(60)))
            guard run == runs else { recognizer.stop(); return nil }
            return stream
        } catch {
            if run == runs { message = Self.broken; state = .idle }
            return nil
        }
    }

    private static let broken = "Voice is not working right now. Type instead."

    private func fail() {
        guard state == .recording else { return }
        guard text == before else { return finish() } // new words arrived: keep them
        grace?.cancel(); grace = nil
        message = Self.broken; state = .idle
    }

    private func finish() {
        guard state == .recording else { return }
        grace?.cancel(); grace = nil
        state = .review
    }

    func stop() {
        guard state == .recording, grace == nil else { return }
        recognizer.stop()
        // the last words arrive after the audio ends: the stream finishes the session, this is only the fallback
        grace = Task { [weak self, finalWait] in
            try? await Task.sleep(for: finalWait)
            guard !Task.isCancelled else { return }
            self?.job?.cancel()
            self?.finish()
        }
    }

    func reset() {
        runs += 1
        if state == .recording || starting { recognizer.stop() }
        grace?.cancel(); grace = nil
        job?.cancel()
        state = .idle; text = ""; fixed = []; message = nil
    }
}
