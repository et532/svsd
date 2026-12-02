import SwiftUI
import SwiftData

/// Invisible: copies each person's gender into `Blobs.registry` so avatars (which only know an id) draw from the right blob pool.
/// Its own view, so a change to the people list re-runs only this and not the whole shell.
struct GenderSync: View {
    @Query private var people: [Person]
    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .task { PhotoStore.loadAll() }
            .onChange(of: people.map(\.gender), initial: true) {
                var map: [String: Gender] = [:]
                for p in people { if let g = Gender(rawValue: p.gender), g != .other { map[p.id] = g } }
                if map != Blobs.registry.genders { Blobs.registry.genders = map }
            }
    }
}
