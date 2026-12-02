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
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @State private var askConsent = false
    @State private var shareURL: URL?
    @State private var lastShared: URL?
    @State private var importing = false
    @State private var replay = false
    private var version: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "1.0") (\(i?["CFBundleVersion"] as? String ?? "1"))"
    }

    // Layout after Bevel's settings (large title under a close button, grouped rounded cards, an icon tile on every row),
    // in Peepl's own colors and type (DESIGN-FOUNDATION.md). Native controls stay: toggle, segmented picker, sheets.
    private func head(_ t: String) -> some View { Text(t).font(Theme.font(14, .medium)).foregroundStyle(Theme.inkMuted).padding(.leading, 4).padding(.top, 8) }
    private func foot(_ t: String) -> some View { Text(t).font(Theme.font(13)).foregroundStyle(Theme.inkMuted).padding(.horizontal, 4) }

    /// A stack of rows in one pastel card, with hairlines between them.
    private func card<C: View>(@ViewBuilder _ rows: () -> C) -> some View {
        VStack(spacing: 0, content: rows).pastel(in: RoundedRectangle(cornerRadius: 20))
    }
    private func tile(_ symbol: String) -> some View {
        Image(systemName: symbol).font(Theme.font(15, .medium)).foregroundStyle(Theme.ink)
            .frame(width: 34, height: 34)
    }
    private func line<T: View>(_ symbol: String, _ title: String, @ViewBuilder trailing: () -> T = { EmptyView() }) -> some View {
        HStack(spacing: 14) {
            tile(symbol)
            Text(title).font(Theme.font(16)).foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            trailing()
        }.padding(.horizontal, 14).frame(minHeight: 58)
    }
    private func tap<T: View>(_ symbol: String, _ title: String, chevron: Bool = true, _ action: @escaping () -> Void, @ViewBuilder trailing: () -> T = { EmptyView() }) -> some View {
        Button(action: action) {
            line(symbol, title) { trailing(); if chevron { Image(systemName: "chevron.right").font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted) } }.contentShape(.rect)
        }.buttonStyle(PressStyle(scale: 0.98))
    }
    private var rule: some View { Rectangle().fill(Theme.edge).frame(height: 1).padding(.leading, 62) }
    private func openIOSSettings() { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(Theme.font(18, .medium)).foregroundStyle(Theme.ink)
                        .frame(width: 54, height: 54).pastel(in: Circle())
                }
                .buttonStyle(PressStyle(scale: 0.92)).accessibilityLabel("Close").accessibilityIdentifier("Done")
                Text("Settings").font(Theme.font(32)).tracking(-1.28).foregroundStyle(Theme.ink).padding(.top, 14).padding(.bottom, 6)

                head("Appearance")
                Picker("Appearance", selection: $appearance) { ForEach(Appearance.allCases) { Text($0.rawValue.capitalized).tag($0) } }.pickerStyle(.segmented)
                    .controlSize(.extraLarge)

                head("Your data")
                card {
                    tap("square.and.arrow.up", "Back up") {
                        do { shareURL = try BackupFile.export(people: people); lastShared = shareURL; BackupReminder.recordBackup(count: people.count) } catch { nav.say("Could not make the backup: \(error.localizedDescription)") }
                    }
                    rule
                    tap("square.and.arrow.down", "Restore") { importing = true }
                }
                foot("Everyone you add stays on this device. Back up saves them to one file.")

                head("AI on this phone")
                card {
                    line("sparkles", LocalAI.statusLine(reason: aiReason).title)
                    if aiReason == "Apple Intelligence is turned off in Settings." { rule; tap("gearshape", "Open iOS Settings", openIOSSettings) }
                }
                foot(LocalAI.statusLine(reason: aiReason).detail)

                head("AI help from OpenAI")
                card {
                    HStack(spacing: 14) {
                        tile("cloud")
                        Toggle("Use OpenAI", isOn: Binding(
                            get: { openAI },
                            set: { on in if !on { openAI = false } else if Consent.agreed { openAI = true } else { askConsent = true } }))
                            .font(Theme.font(16)).foregroundStyle(Theme.ink)
                    }.padding(.horizontal, 14).frame(minHeight: 58)
                }
                foot("Off: everything stays on this phone and Peepl uses its built-in search and templates. On: the notes you add, your search questions with short facts about everyone in your list (job, city, where you met, tags, story and recent moments), and message drafts are sent to OpenAI. Names are not sent as their own field, but stories, moments and notes you type may mention people by name. Nothing is shared with other users.")

                head("Permissions")
                card { tap("bell", "Notifications & permissions", openIOSSettings) }

                head("About")
                card {
                    tap("questionmark.circle", "How Peepl works") { nav.replaying = true; replay = true }
                    rule
                    line("info.circle", "Version") { Text(version).font(Theme.font(15)).foregroundStyle(Theme.inkMuted) }
                }
                foot("Your people stay on this phone unless you turn on AI help from OpenAI above. Voice notes are never sent to OpenAI. They are turned into text by Apple: on this phone when your language supports it, otherwise Apple may process the audio on its servers. Nothing is shared with other users.")
            }
            .padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 40)
        }
        .background(Theme.mapGround.ignoresSafeArea())
        .font(Theme.font(16)).tint(Theme.ink)
        .preferredColorScheme(appearance.scheme) // the sheet is its own presentation, so it needs the choice too to change live
        .onAppear { if openAI && !Consent.agreed { openAI = false } }
        .sheet(isPresented: $askConsent) {
            ConsentView(onAgree: { Consent.agree(); openAI = true; askConsent = false }, onCancel: { askConsent = false })
        }
        .onChange(of: scenePhase) { _, p in if p == .active { aiReason = LocalAI.unavailableReason } }
        .sheet(item: $shareURL, onDismiss: { BackupReminder.cleanup(lastShared); lastShared = nil }) { ShareSheet(url: $0) }
        .backupImporter(isPresented: $importing)
        .fullScreenCover(isPresented: $replay) { OnboardingFlow(replay: true) { replay = false; nav.replaying = false } }
    }
}
