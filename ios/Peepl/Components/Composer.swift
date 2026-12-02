import SwiftUI
import Speech
import AVFoundation

/// Shared input: type, or talk (built-in VoiceSession) with names outlined for fixing when `people` is given.
struct Composer: View {
    let placeholder: String
    var autofocus = false
    var docked = false // at the bottom of the screen, as tall as the ask bar
    let onSend: (String) -> Void
    var onMic: (() -> Void)?
    var people: [any Named]?
    var startVoice = false // open already listening (the ask bar's mic)
    var primer = false // Add only: first mic tap asks permission with a short explanation (ONBOARDING.md 6f)
    var onText: ((String) -> Void)? // live text (typed, or streaming while talking), for Add's checklist

    // The mic / stop / send circles sit `inset` from the box's top, bottom and right; the box corner is concentric with them.
    private static let button: CGFloat = 40
    private var inset: CGFloat { docked ? (AskBar.height - Self.button) / 2 : 6 }
    private var radius: CGFloat { Self.button / 2 + inset }
    private static let textInset: CGFloat = 10 // text starts this far inside `inset`

    @State private var text = ""
    @State private var voice = VoiceSession()
    @State private var plain = true
    @State private var sends = 0
    @State private var showPrimer = false
    @State private var micOff = false
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var recording: Bool { voice.state == .recording }
    private var showNote: Bool { (voice.state == .review && !plain && people != nil) || fixing != nil }
    /// Typed note: the caret offset of the name just tapped, which opens that name for retyping (cleared text, ghost of the old).
    @State private var fixing: Int?
    @State private var selection: TextSelection?
    @State private var lastTextChange = Date.distantPast
    private var snap: Animation? { Motion.animation(Motion.snap, reduce: reduce) }
    private var swap: AnyTransition { reduce ? .opacity : .scale.combined(with: .opacity) }
    private var trimmed: String { (recording ? "" : text).trimmingCharacters(in: .whitespacesAndNewlines) }

    init(placeholder: String, autofocus: Bool = false, onSend: @escaping (String) -> Void, onMic: (() -> Void)? = nil,
         people: [any Named]? = nil, startVoice: Bool = false, docked: Bool = false, primer: Bool = false, onText: ((String) -> Void)? = nil) {
        self.placeholder = placeholder; self.autofocus = autofocus; self.onSend = onSend; self.onMic = onMic; self.people = people
        self.startVoice = startVoice; self.docked = docked; self.primer = primer; self.onText = onText
    }

    private func listen() {
        if primer {
            switch MicPrimer.action(seen: UserDefaults.standard.bool(forKey: OnboardingState.micPrimerKey), undetermined: Self.micUndetermined, denied: Self.micDenied) {
            case .primer: focused = false; showPrimer = true; return
            case .deniedLine: focused = false; micOff = true; return
            case .listen: micOff = false
            }
        }
        startListening()
    }
    private func choosePrimer(allow: Bool) {
        UserDefaults.standard.set(true, forKey: OnboardingState.micPrimerKey)
        showPrimer = false
        guard allow else { focused = true; return }
        Task { if await AppleSpeechRecognizer().authorize() { startListening() } else { micOff = true } }
    }
    // Scripted / denied test recognizers skip the system prompts, so they skip the primer too.
    private static var scripted: Bool { UserDefaults.standard.string(forKey: "PeeplVoiceScript") != nil || UserDefaults.standard.bool(forKey: "PeeplVoiceDenied") }
    private static var micUndetermined: Bool {
        !scripted && (SFSpeechRecognizer.authorizationStatus() == .notDetermined || AVAudioApplication.shared.recordPermission == .undetermined)
    }
    private static var micDenied: Bool {
        !scripted && (SFSpeechRecognizer.authorizationStatus() == .denied || AVAudioApplication.shared.recordPermission == .denied)
    }

    private func startListening() {
        if let onMic { onMic(); return }
        focused = false
        let sorted = (people as? [Person])?.sorted { $0.lastContacted > $1.lastContacted } ?? (people ?? [])
        Task { await voice.start(names: sorted.map(\.name), after: text) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
        // its own line, not the placeholder: it must show even when there is text in the field
        if let m = voice.message {
            Text(m).font(Theme.font(13)).foregroundStyle(Theme.inkMuted).padding(.horizontal, Self.textInset).padding(.top, 6)
                .transition(.opacity.combined(with: reduce ? .identity : .move(edge: .top)))
        }
        if showPrimer {
            VStack(alignment: .leading, spacing: 10) {
                Text("Peepl listens only while you hold the mic, to turn your voice into a note.").font(Theme.font(14)).foregroundStyle(Theme.ink)
                HStack(spacing: 10) {
                    Button { choosePrimer(allow: true) } label: {
                        Text("Allow microphone").font(Theme.font(14, .medium)).foregroundStyle(.white).padding(.horizontal, 14).frame(height: 44).background(Theme.night, in: .capsule)
                    }
                    Button { choosePrimer(allow: false) } label: {
                        Text("Type instead").font(Theme.font(14, .medium)).foregroundStyle(Theme.ink).padding(.horizontal, 14).frame(height: 44)
                    }
                }
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading).glass(radius - inset).padding(.bottom, inset).transition(.opacity)
        }
        if micOff {
            HStack {
                Text("Microphone is off. You can type instead, or turn it on in Settings.").font(Theme.font(13)).foregroundStyle(Theme.inkMuted)
                Button { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } } label: { Text("Open Settings").hitArea(0, 12) }
                    .font(Theme.font(13, .medium)).foregroundStyle(Theme.ink)
            }
            .padding(.horizontal, Self.textInset).padding(.top, 6)
        }
        if recording && !voice.text.isEmpty { transcript }
        HStack(alignment: .bottom, spacing: 8) {
            if recording {
                Waveform(level: { voice.recognizer.level }).frame(height: Self.button).padding(.leading, Self.textInset)
                    .transition(.opacity.combined(with: reduce ? .identity : .scale(scale: 0.8, anchor: .leading)))
                Button { voice.stop() } label: {
                    Image(systemName: "stop.fill").font(Theme.font(16)).foregroundStyle(.white)
                        .symbolEffect(.pulse, isActive: !reduce) // listening
                        .frame(width: Self.button, height: Self.button).background(Theme.night, in: .circle).hitArea(2, 2)
                }
                .buttonStyle(PressStyle(scale: 0.9)).accessibilityLabel("Stop").transition(swap)
            } else {
                field
                Button { listen() } label: {
                    Image(systemName: "mic").font(Theme.font(18)).foregroundStyle(Theme.ink).frame(width: Self.button, height: Self.button).hitArea(2, 2)
                }
                .buttonStyle(PressStyle(scale: 0.9)).accessibilityLabel("Voice").transition(swap)
            }
            if !trimmed.isEmpty {
                Button { sends += 1; onSend(trimmed); text = ""; voice.reset(); plain = true } label: {
                    Image(systemName: "arrow.up").font(Theme.font(16, .semibold)).foregroundStyle(.white)
                        .frame(width: Self.button, height: Self.button).background(Theme.night, in: .circle).hitArea(2, 2)
                }
                .buttonStyle(PressStyle(scale: 0.9)).accessibilityLabel("Send").transition(.scale.combined(with: .opacity))
            }
        }
        }
        .padding(inset)
        .clipShape(RoundedRectangle(cornerRadius: radius)) // words appear at their final spot while the box is still growing
        .pastel(in: RoundedRectangle(cornerRadius: radius), tint: Theme.lavender)
        .overlay { // focus: a faint border
            RoundedRectangle(cornerRadius: radius).stroke(Theme.ink.opacity(focused ? 0.18 : 0), lineWidth: 1).allowsHitTesting(false)
        }
        .animation(snap, value: trimmed.isEmpty)
        .animation(snap, value: recording)
        .animation(snap, value: voice.text.isEmpty)
        .animation(snap, value: focused)
        .animation(snap, value: voice.message)
        .animation(snap, value: showPrimer)
        .onChange(of: recording ? voice.text : text) { _, t in onText?(t) }
        // shortcut: wrapped lines are guessed from the length (~28 chars a line); upgrade by measuring the field
        .animation(snap, value: text.count / 28 + text.filter(\.isNewline).count)
        .sensoryFeedback(trigger: recording) { _, new in .impact(weight: new ? .medium : .light) }
        .sensoryFeedback(.impact(weight: .light), trigger: sends)
        .sensoryFeedback(.warning, trigger: voice.message) { _, new in new != nil }
        .onAppear { if startVoice { listen() } else if autofocus { focused = true } }
        .onDisappear { voice.reset() } // a closed screen must not keep the mic on
        .onChange(of: voice.state) { _, s in
            if s == .review { text = voice.text; plain = people == nil }
        }
    }

    /// While talking: the words so far, full width above the waveform, following the newest.
    private var transcript: some View {
        capped {
            if let people {
                note(NameNote(text: .constant(voice.text), fixed: .constant([]), people: people, onPlain: {}, interactive: false))
            } else {
                Text(voice.text).font(Theme.font(16)).foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 9).padding(.leading, Self.textInset)
            }
        }
        .defaultScrollAnchor(.bottom)
        .padding(.trailing, Self.textInset)
    }

    /// Dictated text stops growing at 144 pt and scrolls.
    private func capped(@ViewBuilder _ content: () -> some View) -> some View {
        ScrollView(content: content).frame(maxHeight: 144).fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("transcript")
    }

    // NameNote brings 6 pt leading and 10 pt vertical padding of its own; trimmed so one line is no taller than the button
    private func note(_ n: NameNote) -> some View { n.padding(.leading, Self.textInset - 6).padding(.vertical, -1.5) }

    /// A tap (not typing) that lands inside a name or place the note outlines: open it for retyping, old spelling ghosted.
    private func tappedName(_ people: [any Named]) {
        guard !recording, fixing == nil, Date().timeIntervalSince(lastTextChange) > 0.3, let sel = selection,
              case .selection(let r) = sel.indices, r.isEmpty else { return }
        // the selection can arrive a beat before the text it belongs to (a stale index traps in `distance`), so go through UTF-16 offsets
        guard r.upperBound <= text.endIndex else { return }
        let off = min(r.lowerBound.utf16Offset(in: text), text.utf16.count)
        guard let before = String(text.utf16.prefix(off)) else { return }
        let at = before.count
        var pos = 0
        for (i, seg) in NameFixes.splitNames(text, names: NameFixes.outlines(text, people: people)).enumerated() {
            if i % 2 == 1, at >= pos, at < pos + seg.count { fixing = at; return }
            pos += seg.count
        }
    }

    @ViewBuilder private var field: some View {
        if showNote, let people {
            capped { note(NameNote(text: $text, fixed: $voice.fixed, people: people, onPlain: { plain = true; fixing = nil; focused = true },
                                   startOffset: fixing, onDone: fixing == nil ? nil : { fixing = nil; focused = true })) }
                .defaultScrollAnchor(.bottom, for: .initialOffset) // opens at the end of the note, then stays where you put it
        } else {
            // With names to outline, the typed words are drawn by NameOutlines (bold + outline) and the field's own text is
            // clear; both sit in one scroll view so they move together. Without people it is a plain field.
            if let people {
                ScrollView {
                    ZStack(alignment: .topLeading) {
                        if !text.isEmpty { NameOutlines(text: text, people: people).frame(maxWidth: .infinity, alignment: .leading) }
                        TextField("", text: $text, selection: $selection, prompt: Text(placeholder).foregroundStyle(Theme.inkMuted), axis: .vertical)
                            .font(Theme.font(16)).foregroundStyle(.clear).tint(Theme.ink)
                            .accessibilityIdentifier("composer").focused($focused)
                            .onChange(of: text) { lastTextChange = Date() }
                            .onChange(of: selection) { Task { try? await Task.sleep(for: .milliseconds(80)); tappedName(people) } } // after the text it belongs to has landed
                    }
                    .padding(.vertical, 9).padding(.leading, Self.textInset).frame(minHeight: Self.button)
                }
                .defaultScrollAnchor(.bottom) // follows the newest words once the note passes 144 pt
                .frame(maxHeight: 144).fixedSize(horizontal: false, vertical: true)
            } else {
                TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(Theme.inkMuted), axis: .vertical)
                    .font(Theme.font(16)).foregroundStyle(Theme.ink)
                    .accessibilityIdentifier("composer")
                    .lineLimit(1...6).focused($focused) // 6 lines ≈ the web's 144 pt cap; a maxHeight frame made it greedy
                    .padding(.vertical, 9).padding(.leading, Self.textInset).frame(minHeight: Self.button)
            }
        }
    }
}
