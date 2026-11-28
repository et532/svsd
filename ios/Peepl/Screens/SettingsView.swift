import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Glass round button at the top right of Connections; opens Settings.
struct SettingsButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "gearshape.fill").font(Theme.font(18)).foregroundStyle(Theme.ink)
                .frame(width: 54, height: 54).pastel(in: Circle())
        }
        .buttonStyle(PressStyle(scale: 0.92))
        .accessibilityLabel("Settings")
    }
}

extension LocalAI {
    /// Settings line for the on-device model: `reason` is `unavailableReason`.
    static func statusLine(reason: String?) -> (title: String, detail: String) {
        guard let reason else {
            return ("On", "On. Peepl uses Apple Intelligence on this phone to read your questions and explain results. Nothing leaves your phone.")
        }
        return (reason, "\(reason) Peepl still works: search and notes use its built-in rules.")
    }
}

struct SettingsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var aiReason = LocalAI.unavailableReason
    @Environment(Nav.self) private var nav
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Person.name) private var people: [Person]
    @AppStorage(AIClient.enabledKey) private var openAI = false
    @State private var askConsent = false
    @State private var shareURL: URL?
    @State private var lastShared: URL?
    @State private var importing = false
    @State private var replay = false
    private var version: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "1.0") (\(i?["CFBundleVersion"] as? String ?? "1"))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Your data") {
                    Button("Back up") {
                        do { shareURL = try BackupFile.export(people: people); lastShared = shareURL; BackupReminder.recordBackup(count: people.count) } catch { nav.say("Could not make the backup: \(error.localizedDescription)") }
                    }
                    Button("Restore") { importing = true }
                    Text("Everyone you add stays on this device. Back up saves them to one file.").font(Theme.font(13)).foregroundStyle(Theme.inkMuted)
                }
                Section {
                    Text(LocalAI.statusLine(reason: aiReason).title)
                    if aiReason == "Apple Intelligence is turned off in Settings." {
                        Button("Open iOS Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
                    }
                } header: { Text("AI on this phone") } footer: {
                    Text(LocalAI.statusLine(reason: aiReason).detail)
                }
                Section {
                    Toggle("Use OpenAI", isOn: Binding(
                        get: { openAI },
                        set: { on in
                            if !on { openAI = false } else if Consent.agreed { openAI = true } else { askConsent = true }
                        }))
                } header: { Text("AI help from OpenAI") } footer: {
                    Text("Off: everything stays on this phone and Peepl uses its built-in search and templates. On: the notes you add, your search questions with short facts about everyone in your list (job, city, where you met, tags, story and recent moments), and message drafts are sent to OpenAI. Names are not sent as their own field, but stories, moments and notes you type may mention people by name. Nothing is shared with other users.")
                }
                Section("Notifications & permissions") {
                    Button("Open iOS Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
                }
                Section("About") {
                    Button("How Peepl works") { nav.replaying = true; replay = true }
                    LabeledContent("Version", value: version)
                    Text("Your people stay on this phone unless you turn on AI help from OpenAI above. Voice notes are never sent to OpenAI. They are turned into text by Apple: on this phone when your language supports it, otherwise Apple may process the audio on its servers. Nothing is shared with other users.").font(Theme.font(13)).foregroundStyle(Theme.inkMuted)
                }
            }
            .font(Theme.font(16)).tint(Theme.night)
            .onAppear { if openAI && !Consent.agreed { openAI = false } }
            .sheet(isPresented: $askConsent) {
                ConsentView(onAgree: { Consent.agree(); openAI = true; askConsent = false }, onCancel: { askConsent = false })
            }
            .onChange(of: scenePhase) { _, p in if p == .active { aiReason = LocalAI.unavailableReason } }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $shareURL, onDismiss: { BackupReminder.cleanup(lastShared); lastShared = nil }) { ShareSheet(url: $0) }
            .backupImporter(isPresented: $importing)
            .fullScreenCover(isPresented: $replay) { OnboardingFlow(replay: true) { replay = false; nav.replaying = false } }
        }
    }
}
