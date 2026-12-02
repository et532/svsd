import SwiftUI
import UIKit
import Observation

// The "Blob club" avatars: each person gets one of 18 blobs (same hash as the web app's blobs.ts, so people match).
struct Blob { let soft: [String]; let base, mid, accent, deep: String; var cutout = false } // cutout: transparent PNG shown whole, not a cropped photo

/// Which blob pool a person draws from (the Figma "Blob club": 24 masculine, 24 feminine). "other" draws from all 48.
enum Gender: String { case male, female, other }

enum Blobs {
    static let all: [(name: String, blob: Blob)] = [
        ("mint", Blob(soft: ["c6f2e3", "6fcfc0"], base: "113d48", mid: "278c79", accent: "d49b45", deep: "154c5b")),
        ("lilac", Blob(soft: ["e4d9ff", "a99cf0"], base: "272152", mid: "7562c4", accent: "e39fb8", deep: "382d70")),
        ("coral", Blob(soft: ["ffcdbf", "ff8c7a"], base: "45201d", mid: "d9604c", accent: "efb15a", deep: "74282a")),
        ("sky", Blob(soft: ["cfe6ff", "7fb6f2"], base: "132f4d", mid: "3c82d2", accent: "9bd0c4", deep: "1c4877")),
        ("pistachio", Blob(soft: ["e6f5c0", "a9d46a"], base: "22351b", mid: "78a83c", accent: "e3bf48", deep: "33501f")),
        ("apricot", Blob(soft: ["ffe0b8", "f0a95a"], base: "44291a", mid: "d9853a", accent: "f0c46a", deep: "743c1d")),
        ("aqua", Blob(soft: ["c4f1f5", "5fc9d6"], base: "0f3943", mid: "28a3b2", accent: "97d49c", deep: "145764")),
        ("rose", Blob(soft: ["ffd6df", "f291a8"], base: "481d2c", mid: "d25f7b", accent: "f0ad8c", deep: "742a42")),
        ("mango", Blob(soft: ["ffe7a6", "f5b73d"], base: "45300f", mid: "dd9c28", accent: "ec7849", deep: "745012")),
        ("sage", Blob(soft: ["dfe8d6", "93a98a"], base: "232f29", mid: "6c8b6c", accent: "c6ad78", deep: "394b3b")),
        ("jelly", Blob(soft: ["e8dcff", "b39cf0"], base: "2b2250", mid: "8a6fd1", accent: "ec9fc4", deep: "412f77")),
        ("indigo", Blob(soft: ["d5dcff", "7d8ef0"], base: "1a2054", mid: "4c60d4", accent: "8bcdec", deep: "29348c")),
        ("lemon", Blob(soft: ["fff1b8", "f2cf5c"], base: "3c3512", mid: "d2b32d", accent: "8bc268", deep: "685812")),
        ("peach", Blob(soft: ["ffe0d2", "f7a68c"], base: "47261f", mid: "e17f67", accent: "f2c078", deep: "74392e")),
        ("tangerine", Blob(soft: ["ffd2ae", "f58a3c"], base: "462310", mid: "e8772a", accent: "f1bd49", deep: "743512")),
        ("jade", Blob(soft: ["c8f0d6", "3fae78"], base: "0f3829", mid: "2e9967", accent: "d1b159", deep: "14573d")),
        ("opal", Blob(soft: ["d9dcff", "8f9ef5"], base: "1f2551", mid: "6b7bdb", accent: "e0a3d3", deep: "2e3987")),
        ("orchid", Blob(soft: ["ffd8f0", "ee8fcf"], base: "471d42", mid: "cf62b0", accent: "f0ad9e", deep: "742a68")),
    ]

    /// The 30 newer blobs from the Figma (transparent cutouts), 15 masculine then 15 feminine.
    static let cutouts: [(name: String, blob: Blob)] = [
        ("lagoon", Blob(soft: ["e6ffff", "c6faf9"], base: "2b3333", mid: "a7d1d1", accent: "aacaed", deep: "495757", cutout: true)),
        ("cobalt", Blob(soft: ["dee8ff", "b6cbfa"], base: "282b33", mid: "98aad1", accent: "ac98ed", deep: "444a57", cutout: true)),
        ("wisteria", Blob(soft: ["fff3f8", "fae0eb"], base: "332f31", mid: "d1bdc6", accent: "edccc9", deep: "575153", cutout: true)),
        ("puddle", Blob(soft: ["f1fff8", "ddfaea"], base: "2f3331", mid: "bad1c5", accent: "c5eded", deep: "505753", cutout: true)),
        ("ember", Blob(soft: ["ffdac5", "fab085"], base: "33251d", mid: "d18f68", accent: "ede16b", deep: "573f31", cutout: true)),
        ("pebble", Blob(soft: ["fffaf6", "faefe7"], base: "333130", mid: "d1c9c2", accent: "edecd2", deep: "575452", cutout: true)),
        ("matcha", Blob(soft: ["fbffea", "f1face"], base: "32332c", mid: "cad1ae", accent: "c3edb3", deep: "55574b", cutout: true)),
        ("glacier", Blob(soft: ["e6f8ff", "c6ebfa"], base: "2b3133", mid: "a7c5d1", accent: "aab6ed", deep: "495357", cutout: true)),
        ("melon", Blob(soft: ["f4ffec", "e4fad1"], base: "30332d", mid: "c0d1b1", accent: "b7edbc", deep: "51574c", cutout: true)),
        ("persimmon", Blob(soft: ["ffccbb", "fa9574"], base: "331d16", mid: "d17050", accent: "edd16b", deep: "573125", cutout: true)),
        ("nimbus", Blob(soft: ["f5faff", "e5f0fa"], base: "303233", mid: "c1c9d1", accent: "d1d0ed", deep: "525457", cutout: true)),
        ("denim", Blob(soft: ["ebf5ff", "d0e6fa"], base: "2d3033", mid: "afc1d1", accent: "b6b5ed", deep: "4c5257", cutout: true)),
        ("dewdrop", Blob(soft: ["eefffe", "d6faf7"], base: "2e3333", mid: "b5d1cf", accent: "bdd7ed", deep: "4e5756", cutout: true)),
        ("citron", Blob(soft: ["fff5d8", "fae5aa"], base: "332f25", mid: "d1bf8d", accent: "d2ed8c", deep: "575140", cutout: true)),
        ("mist", Blob(soft: ["fefffa", "f7faef"], base: "333332", mid: "cfd1c9", accent: "e0edde", deep: "565754", cutout: true)),
        ("butter", Blob(soft: ["fff5da", "fae5ae"], base: "332f26", mid: "d1bf91", accent: "d5ed90", deep: "575141", cutout: true)),
        ("berry", Blob(soft: ["ffd5d7", "faa4a8"], base: "332425", mid: "d1888b", accent: "edb986", deep: "573d3f", cutout: true)),
        ("mochi", Blob(soft: ["fffaf4", "faeee3"], base: "333130", mid: "d1c8bf", accent: "ecedcd", deep: "575451", cutout: true)),
        ("sprout", Blob(soft: ["fbffdd", "f2fab5"], base: "323328", mid: "cad197", accent: "b5ed97", deep: "545743", cutout: true)),
        ("guava", Blob(soft: ["fff8f1", "faeadd"], base: "33312f", mid: "d1c5bb", accent: "ededc6", deep: "575350", cutout: true)),
        ("sorbet", Blob(soft: ["fff1f0", "faddda"], base: "332f2f", mid: "d1bab9", accent: "edddc2", deep: "57504f", cutout: true)),
        ("papaya", Blob(soft: ["ffddc4", "fab683"], base: "33261c", mid: "d19466", accent: "ede96b", deep: "574030", cutout: true)),
        ("petal", Blob(soft: ["ffe2de", "fabeb6"], base: "332928", mid: "d19f99", accent: "edd099", deep: "574644", cutout: true)),
        ("fig", Blob(soft: ["ffe8f5", "facbe5"], base: "332c30", mid: "d1abc0", accent: "edb0b0", deep: "574a51", cutout: true)),
        ("tulip", Blob(soft: ["ffd0dd", "fa9bb4"], base: "332227", mid: "d17f94", accent: "ed9c7d", deep: "573a42", cutout: true)),
        ("clover", Blob(soft: ["c3ffe1", "81fabd"], base: "1b3327", mid: "63d19a", accent: "6be8ed", deep: "2e5742", cutout: true)),
        ("nectar", Blob(soft: ["ffd7c5", "faa984"], base: "33241c", mid: "d18867", accent: "edda6b", deep: "573c30", cutout: true)),
        ("plum", Blob(soft: ["f7eaff", "e9cefa"], base: "302c33", mid: "c3aed1", accent: "edb3e5", deep: "524b57", cutout: true)),
        ("seashell", Blob(soft: ["fff9f4", "faede2"], base: "333130", mid: "d1c8bf", accent: "ededcc", deep: "575451", cutout: true)),
        ("bubblegum", Blob(soft: ["ffdde1", "fab3bd"], base: "332729", mid: "d1969e", accent: "edb895", deep: "574346", cutout: true)),
    ]

    private static let maleOriginals = ["mint", "sky", "aqua", "mango", "sage", "indigo", "tangerine", "jade", "opal"]
    private static let femaleOriginals = ["lilac", "coral", "pistachio", "apricot", "rose", "jelly", "lemon", "peach", "orchid"]
    private static let maleNames = maleOriginals + cutouts.prefix(15).map(\.name)
    private static let femaleNames = femaleOriginals + cutouts.suffix(15).map(\.name)
    private static func pool(_ g: Gender) -> [String] { g == .male ? maleNames : g == .female ? femaleNames : maleNames + femaleNames }
    private static let byName: [String: Blob] = Dictionary(uniqueKeysWithValues: (all + cutouts).map { ($0.name, $0.blob) })

    /// Genders by person id, kept up to date by `GenderSync`; an avatar reads it in its body, so it redraws when a gender changes.
    @Observable final class Registry { var genders: [String: Gender] = [:]; var photos: [String: UIImage] = [:] }
    static let registry = Registry()

    private static let assigned: [String: String] = [
        "jordan-lee": "mint", "daniel-okafor": "sky", "sofia-ramirez": "opal", "aisha-khan": "indigo", "priya-nair": "lilac",
        "tom-becker": "sage", "hannah-cohen": "jelly", "noah-patel": "aqua", "ana-ruiz": "jade", "maya-chen": "coral",
        "kenji-watanabe": "tangerine", "omar-haddad": "apricot", "jordan-smith": "peach", "zara-ahmed": "rose",
        "grace-kim": "pistachio", "lucas-silva": "lemon", "emma-wright": "orchid", "liam-oconnor": "mango",
    ]

    // FNV-1a over UTF-16 units, like the web app's charCodeAt hash.
    private static func hash(_ id: String) -> UInt32 {
        var h: UInt32 = 2166136261
        for c in id.utf16 { h = (h ^ UInt32(c)) &* 16777619 }
        return h
    }

    static func name(for id: String, gender: Gender? = nil) -> String {
        if let a = assigned[id] { return a }
        let p = pool(gender ?? registry.genders[id] ?? .other)
        return p[Int(hash(id)) % p.count]
    }
    static func blob(for id: String) -> Blob { byName[name(for: id)]! }

    private static let cache = NSCache<NSString, UIImage>()
    static func image(_ name: String) -> UIImage? {
        if let c = cache.object(forKey: name as NSString) { return c }
        guard let path = Bundle.main.path(forResource: name, ofType: "png") ?? Bundle.main.path(forResource: name, ofType: "jpg"),
              let img = UIImage(contentsOfFile: path) else { return nil }
        cache.setObject(img, forKey: name as NSString)
        return img
    }
}

// The Figma "Profile" avatar: a circle with a white ring, filled with a close crop of the blob photo.
struct Avatar: View {
    let id: String
    var size: CGFloat = 40
    var ignoringPhoto = false // the editor's preview of "use the blob again"

    var body: some View {
        let blob = Blobs.blob(for: id)
        ZStack {
            LinearGradient(colors: blob.soft.map { Color(hex: $0) }, startPoint: .top, endPoint: .bottom)
            if !ignoringPhoto, let photo = Blobs.registry.photos[id] { Image(uiImage: photo).resizable().scaledToFill() }
            else if let img = Blobs.image(Blobs.name(for: id)) {
                if blob.cutout { Image(uiImage: img).resizable().scaledToFit().scaleEffect(1.12) }
                else { Image(uiImage: img).resizable().scaledToFill().scaleEffect(size >= 60 ? 2.3 : 2.6) }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color(light: "ffffff", dark: "000000"), lineWidth: 2)) // white ring in light mode, black in dark
    }
}
