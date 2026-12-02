import SwiftUI
import SwiftData

@main
struct PeeplApp: App {
    // -PeeplInMemory YES: a throwaway store, so every UI test starts from the same people
    private let container = Result { try PeeplStore.container(inMemory: UserDefaults.standard.bool(forKey: "PeeplInMemory")) }

    init() {
        #if DEBUG
        // -PeeplResetAI YES, UI tests only: start with the OpenAI switch off and no consent saved from an earlier run.
        // (A launch-argument value would shadow what the app writes, so the keys are removed instead.)
        if UserDefaults.standard.bool(forKey: "PeeplResetAI") {
            UserDefaults.standard.removeObject(forKey: AIClient.enabledKey)
            Consent.defaults.removeObject(forKey: Consent.key)
        }
        #endif
    }

    @AppStorage(Appearance.key) private var appearance = Appearance.system

    var body: some Scene {
        WindowGroup {
            switch container {
            case .success(let c): RootView().modelContainer(c).preferredColorScheme(appearance.scheme)
            case .failure(let error): StoreErrorView(error: error)
            }
        }
    }
}

/// Shown when the saved people can't be opened. Deliberately offers no reset: the store on disk is left exactly as it was.
private struct StoreErrorView: View {
    let error: Error
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Peepl can't open your people right now").font(.title3.weight(.semibold))
            Text("Your data is untouched and still on this phone. Please don't delete the app. Update Peepl or restart your phone, then try again.")
            Text(String(describing: error)).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
