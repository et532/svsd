import Foundation
import SwiftData
@testable import Peepl

/// In-memory container, or on disk at `url` so a test can re-open the same store. Same builder (and migration plan) as the app.
func makeContainer(at url: URL? = nil) throws -> ModelContainer {
    try PeeplStore.container(url: url, inMemory: url == nil)
}
