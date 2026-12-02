import UIKit

/// A person's own picture, replacing their blob. Kept as small JPEG files in Application Support (not in SwiftData, so no schema change);
/// `Blobs.registry.photos` holds the decoded images so an avatar, which only knows an id, can draw it.
enum PhotoStore {
    nonisolated private static var dir: URL {
        let d = URL.applicationSupportDirectory.appending(path: "photos", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    nonisolated private static func file(_ id: String) -> URL { dir.appending(path: "\(id.replacingOccurrences(of: "/", with: "_")).jpg") }

    /// Shrinks to at most 512 pt a side, stores it and shows it. False when the data isn't an image.
    /// Does the file work only (usable off the main thread); `save` also shows it.
    nonisolated static func store(_ data: Data, id: String) -> UIImage? {
        guard let src = UIImage(data: data) else { return nil }
        let scale = min(1, 512 / max(src.size.width, src.size.height, 1))
        let size = CGSize(width: (src.size.width * scale).rounded(), height: (src.size.height * scale).rounded())
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
        let img = UIGraphicsImageRenderer(size: size, format: fmt).image { _ in src.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpg = img.jpegData(compressionQuality: 0.8), (try? jpg.write(to: file(id), options: .atomic)) != nil else { return nil }
        return img
    }

    @MainActor @discardableResult static func save(_ data: Data, id: String) -> Bool {
        guard let img = store(data, id: id) else { return false }
        Blobs.registry.photos[id] = img
        return true
    }

    @MainActor static func remove(_ id: String) {
        try? FileManager.default.removeItem(at: file(id))
        Blobs.registry.photos[id] = nil
    }

    /// The stored JPEG, for a backup.
    nonisolated static func data(_ id: String) -> Data? { try? Data(contentsOf: file(id)) }

    /// At launch: every stored picture into the registry.
    @MainActor static func loadAll() {
        let urls = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        var map: [String: UIImage] = [:]
        for u in urls where u.pathExtension == "jpg" { if let i = UIImage(contentsOfFile: u.path) { map[u.deletingPathExtension().lastPathComponent] = i } }
        if !map.isEmpty { Blobs.registry.photos.merge(map) { $1 } }
    }
}
