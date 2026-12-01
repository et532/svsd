import Speech
import AVFoundation

struct SpeechUnavailable: Error {}

/// Joins dictation results: a final one is settled and kept, an unfinished one is only the latest guess for what follows it.
struct Transcript {
    private var settled = "", guess = ""
    var text: String { Self.join(settled, guess) }
    mutating func add(_ piece: String, final: Bool) {
        if final { settled = Self.join(settled, piece); guess = "" } else { guess = piece }
    }
    /// After a long pause Apple starts the next piece with the stop that ends the last one (". Also remind me").
    static func join(_ a: String, _ b: String) -> String {
        let marks = ".,!?;:"
        var b = b.trimmingCharacters(in: .whitespacesAndNewlines)
        if a.isEmpty || ".!?".contains(a.suffix(1)) { b = String(b.drop { marks.contains($0) || $0 == " " }) }
        guard let first = b.first else { return a }
        return a.isEmpty ? b : a + (marks.contains(first) ? "" : " ") + b
    }
}

/// Apple's on-device long dictation: it keeps everything across pauses and says which words are settled.
/// No mic or audio session in here, so the same file can be run on a Mac against a recording.
final class Dictation {
    private let transcriber: DictationTranscriber
    private let analyzer: SpeechAnalyzer
    private let format: AVAudioFormat
    private let input: AsyncStream<AnalyzerInput>.Continuation
    private var converter: AVAudioConverter? // audio thread only

    init(names: [String]) async throws {
        var found = await DictationTranscriber.supportedLocale(equivalentTo: .current)
        if found == nil { found = await DictationTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US")) }
        guard let locale = found else { throw SpeechUnavailable() }
        transcriber = DictationTranscriber(locale: locale, preset: .progressiveLongDictation)
        // shortcut: first use waits here, with no progress shown, while iOS fetches the speech model; add a status line if that is slow
        if let download = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) { try await download.downloadAndInstall() }
        guard let best = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else { throw SpeechUnavailable() }
        format = best
        analyzer = SpeechAnalyzer(modules: [transcriber])
        let context = AnalysisContext()
        context.contextualStrings[.general] = names
        try await analyzer.setContext(context)
        let (audio, input) = AsyncStream.makeStream(of: AnalyzerInput.self)
        self.input = input
        try await analyzer.start(inputSequence: audio)
    }

    /// The whole dictation so far, each time it changes. Ends after `finish()`. Call once.
    func texts(onEnd: @escaping @Sendable () -> Void) -> AsyncThrowingStream<String, Error> {
        let results = transcriber.results
        return AsyncThrowingStream { out in
            let job = Task {
                var transcript = Transcript()
                do {
                    for try await r in results {
                        transcript.add(String(r.text.characters), final: r.isFinal)
                        out.yield(transcript.text)
                    }
                    out.finish()
                } catch { out.finish(throwing: error) }
            }
            out.onTermination = { _ in job.cancel(); onEnd() }
        }
    }

    func feed(_ buffer: AVAudioPCMBuffer) {
        if converter?.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: format)
            converter?.primeMethod = .none
        }
        let frames = AVAudioFrameCount(Double(buffer.frameLength) * format.sampleRate / buffer.format.sampleRate) + 32
        guard let converter, let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
        var given = false
        let status = converter.convert(to: out, error: nil) { _, state in
            if given { state.pointee = .noDataNow; return nil }
            given = true; state.pointee = .haveData; return buffer
        }
        if status != .error, out.frameLength > 0 { input.yield(AnalyzerInput(buffer: out)) }
    }

    /// No more audio: the last words are settled, then `texts` ends.
    func finish() {
        input.finish()
        Task { [analyzer] in try? await analyzer.finalizeAndFinishThroughEndOfInput() }
    }
}
