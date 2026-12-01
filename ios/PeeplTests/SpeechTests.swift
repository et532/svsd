import XCTest
@testable import Peepl

private final class ThrowingRecognizer: SpeechRecognizer {
    var level: Float = 0
    func authorize() async -> Bool { true }
    func start(contextualStrings: [String]) throws -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: SpeechUnavailable()) }
    }
    func stop() {}
}

/// Takes a while to set the mic up, like the first use of dictation.
private final class SlowStartRecognizer: SpeechRecognizer {
    var level: Float = 0
    private(set) var starts = 0, stops = 0
    func authorize() async -> Bool { true }
    func start(contextualStrings: [String]) async throws -> AsyncThrowingStream<String, Error> {
        starts += 1
        try await Task.sleep(for: .milliseconds(80))
        return AsyncThrowingStream { $0.yield("hello"); $0.finish() }
    }
    func stop() { stops += 1 }
}

/// Hears "hello", then like Apple sends `onStop` only after the audio ends (nil: never answers).
private final class LateRecognizer: SpeechRecognizer {
    var level: Float = 0
    private(set) var started = false, stopped = false
    private let onStop: [String]?
    private let authorizeDelay: Duration
    private var cont: AsyncThrowingStream<String, Error>.Continuation?
    init(onStop: [String]?, authorizeDelay: Duration = .zero) { self.onStop = onStop; self.authorizeDelay = authorizeDelay }
    func authorize() async -> Bool { try? await Task.sleep(for: authorizeDelay); return true }
    func start(contextualStrings: [String]) throws -> AsyncThrowingStream<String, Error> {
        started = true
        return AsyncThrowingStream { cont = $0; $0.yield("hello") }
    }
    func stop() {
        stopped = true
        guard let words = onStop, let c = cont else { return }
        cont = nil
        Task { try? await Task.sleep(for: .milliseconds(30)); words.forEach { c.yield($0) }; c.finish() }
    }
}

@MainActor
final class SpeechTests: XCTestCase {
    override func setUp() {
        let suite = UserDefaults(suiteName: "speech-tests")!
        suite.removePersistentDomain(forName: "speech-tests")
        NameFixes.store = suite
    }
    override func tearDown() { NameFixes.store = .standard }

    private func session(_ script: String, delay: Duration = .milliseconds(1), allowed: Bool = true) -> VoiceSession {
        VoiceSession(recognizer: ScriptedRecognizer(script: script, wordDelay: delay, allowed: allowed))
    }

    func testWordsStreamIntoReview() async {
        let s = session("met Sam at the gym")
        await s.start(names: [])
        XCTAssertEqual(s.state, .review)
        XCTAssertEqual(s.text, "met Sam at the gym")
    }

    func testSavedFixAppliedAndListed() async {
        NameFixes.saveFix(heard: "Jorden", meant: "Jordan")
        let s = session("met Jorden Lee today")
        await s.start(names: [])
        XCTAssertEqual(s.text, "met Jordan Lee today")
        XCTAssertEqual(s.fixed.map(\.heard), ["Jorden"])
        XCTAssertEqual(s.fixed.map(\.meant), ["Jordan"])
    }

    func testDenied() async {
        let s = session("hello", allowed: false)
        await s.start(names: [])
        XCTAssertEqual(s.state, .idle)
        XCTAssertEqual(s.message, "Microphone or speech access is off. Allow it in Settings, or type.")
    }

    func testRecognizerErrorWithNoWords() async {
        let s = VoiceSession(recognizer: ThrowingRecognizer())
        await s.start(names: [])
        XCTAssertEqual(s.state, .idle)
        XCTAssertEqual(s.message, "Voice is not working right now. Type instead.")
    }

    func testStopMidStream() async {
        let s = session("one two three four five six seven eight", delay: .milliseconds(40))
        let run = Task { await s.start(names: []) }
        try? await Task.sleep(for: .milliseconds(120))
        s.stop()
        await run.value
        XCTAssertEqual(s.state, .review)
        XCTAssertFalse(s.text.isEmpty)
        XCTAssertLessThan(s.text.split(separator: " ").count, 8)
    }

    private func stopAfterFirstWords(_ r: LateRecognizer, finalWait: Duration = .seconds(5)) async -> VoiceSession {
        let s = VoiceSession(recognizer: r, finalWait: finalWait)
        let run = Task { await s.start(names: []) }
        try? await Task.sleep(for: .milliseconds(50))
        s.stop()
        await run.value
        return s
    }

    func testStopKeepsLastWords() async {
        let s = await stopAfterFirstWords(LateRecognizer(onStop: ["hello world"]))
        XCTAssertEqual(s.state, .review)
        XCTAssertEqual(s.text, "hello world")
    }

    func testEmptyFinalResultKeepsWords() async {
        let s = await stopAfterFirstWords(LateRecognizer(onStop: [""]))
        XCTAssertEqual(s.text, "hello")
    }

    func testStopGivesUpWithoutFinalResult() async {
        let s = await stopAfterFirstWords(LateRecognizer(onStop: nil), finalWait: .milliseconds(100))
        XCTAssertEqual(s.state, .review)
        XCTAssertEqual(s.text, "hello")
    }

    func testResetWhileRecordingStopsMic() async {
        let r = LateRecognizer(onStop: nil)
        let s = VoiceSession(recognizer: r)
        let run = Task { await s.start(names: []) }
        try? await Task.sleep(for: .milliseconds(50))
        s.reset()
        await run.value
        XCTAssertTrue(r.stopped)
        XCTAssertEqual(s.state, .idle)
    }

    func testResetDuringPermissionNeverStartsMic() async {
        let r = LateRecognizer(onStop: nil, authorizeDelay: .milliseconds(80))
        let s = VoiceSession(recognizer: r)
        let run = Task { await s.start(names: []) }
        try? await Task.sleep(for: .milliseconds(20))
        s.reset()
        await run.value
        XCTAssertFalse(r.started)
        XCTAssertEqual(s.state, .idle)
    }

    func testReset() async {
        let s = session("hello there")
        await s.start(names: [])
        s.reset()
        XCTAssertEqual(s.state, .idle)
        XCTAssertEqual(s.text, "")
        XCTAssertTrue(s.fixed.isEmpty)
    }

    /// Recorded from DictationTranscriber on a recording with 20 s and 12 s pauses (words shortened).
    func testTranscriptKeepsEverythingAcrossPauses() {
        var t = Transcript()
        t.add("Hi there", final: false)
        t.add("Hi there hi there I just met", final: false)
        t.add("Hi there hi there I just met Maya. I will send my plan", final: true)
        t.add(".", final: true)
        t.add(" also", final: false)
        XCTAssertEqual(t.text, "Hi there hi there I just met Maya. I will send my plan. also")
        t.add(". Also remind me", final: false)
        XCTAssertEqual(t.text, "Hi there hi there I just met Maya. I will send my plan. Also remind me")
        t.add(". Also remind me that her birthday is in May.", final: true)
        XCTAssertEqual(t.text, "Hi there hi there I just met Maya. I will send my plan. Also remind me that her birthday is in May.")
    }

    func testTranscriptJoin() {
        XCTAssertEqual(Transcript.join("", " . Hello"), "Hello")
        XCTAssertEqual(Transcript.join("Hello", " world"), "Hello world")
        XCTAssertEqual(Transcript.join("Hello", ", world"), "Hello, world")
        XCTAssertEqual(Transcript.join("Hello.", ". "), "Hello.")
    }

    func testTalkingAgainAddsToTheNote() async {
        let s = session("I met him this semester")
        await s.start(names: [], after: "Met Sam Lee. ")
        XCTAssertEqual(s.text, "Met Sam Lee. I met him this semester")
    }

    func testFailureAfterTypedTextSaysSo() async {
        let s = VoiceSession(recognizer: ThrowingRecognizer())
        await s.start(names: [], after: "Met Sam.")
        XCTAssertEqual(s.state, .idle)
        XCTAssertEqual(s.message, "Voice is not working right now. Type instead.")
    }

    func testTextTypedDuringSetupIsKept() async {
        let s = VoiceSession(recognizer: SlowStartRecognizer())
        var field = ""
        let run = Task { await s.start(names: [], after: field) }
        try? await Task.sleep(for: .milliseconds(20))
        field = "Typed meanwhile."
        await run.value
        XCTAssertEqual(s.text, "Typed meanwhile. hello")
    }

    func testSecondTapDuringSetupOpensOneMic() async {
        let r = SlowStartRecognizer()
        let s = VoiceSession(recognizer: r)
        async let a: Void = s.start(names: [])
        async let b: Void = s.start(names: [])
        _ = await (a, b)
        XCTAssertEqual(r.starts, 1)
        XCTAssertEqual(s.text, "hello")
    }

    func testResetDuringSetupStopsMic() async {
        let r = SlowStartRecognizer()
        let s = VoiceSession(recognizer: r)
        let run = Task { await s.start(names: []) }
        try? await Task.sleep(for: .milliseconds(20))
        s.reset()
        await run.value
        XCTAssertEqual(r.stops, 2) // once to call off the setup, once for the mic that opened anyway
        XCTAssertEqual(s.state, .idle)
        XCTAssertEqual(s.text, "")
    }

}
