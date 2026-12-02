import XCTest
import SwiftData
@testable import Peepl

@MainActor
final class GenderTests: XCTestCase {
    func testPronounsDecide() {
        XCTAssertEqual(Capture.parseGender("I met HIM at a meetup"), .male)
        XCTAssertEqual(Capture.parseGender("SHE loves running"), .female)
        XCTAssertEqual(Capture.parseGender("Met Sam at the gym. He's a designer and his dog is great."), .male)
        XCTAssertEqual(Capture.parseGender("Met Priya. She told me about her startup."), .female)
        XCTAssertEqual(Capture.parseGender("Met Alex at a book club"), .other, "no pronoun, no guess from the name")
        XCTAssertEqual(Capture.parseGender("Met Sam. He said she was late."), .other, "a tie is not guessed")
        XCTAssertEqual(Capture.parseGender("Anthem and Hershey are not pronouns"), .other, "whole words only")
    }

    func testPartnerClauseIsNotCountedForThePersonMet() {
        XCTAssertEqual(Capture.parseGender("Met Austin, girlfriend named Christina. He plays guitar."), .male)
    }

    func testCreatePersonStoresGender() throws {
        let ctx = ModelContext(try makeContainer())
        let she = "Met Rae Okonjo at a book club. She works in law."
        let p = PeopleStore.createPerson(Capture.parsePerson(she, people: []), note: she, in: ctx)
        XCTAssertEqual(p.gender, "female")
        let plain = "Met Kim Lee at a pottery class."
        XCTAssertEqual(PeopleStore.createPerson(Capture.parsePerson(plain, people: []), note: plain, in: ctx).gender, "other")
    }

    func testBlobPoolsFollowGender() {
        let males = Set(["mint", "sky", "aqua", "mango", "sage", "indigo", "tangerine", "jade", "opal"] + Blobs.cutouts.prefix(15).map(\.name))
        let females = Set(["lilac", "coral", "pistachio", "apricot", "rose", "jelly", "lemon", "peach", "orchid"] + Blobs.cutouts.suffix(15).map(\.name))
        XCTAssertEqual(males.count, 24); XCTAssertEqual(females.count, 24); XCTAssertTrue(males.isDisjoint(with: females))
        var seenOther = Set<String>()
        for i in 0..<4000 {
            let id = "person-\(i)"
            XCTAssertTrue(males.contains(Blobs.name(for: id, gender: .male)))
            XCTAssertTrue(females.contains(Blobs.name(for: id, gender: .female)))
            seenOther.insert(Blobs.name(for: id, gender: .other))
        }
        XCTAssertEqual(seenOther, males.union(females), "other can be any of the 48")
        XCTAssertEqual(Blobs.name(for: "jordan-lee", gender: .female), "mint", "the sample people keep their own blob")
    }

    func testEveryBlobHasAnImageAndColours() {
        for (name, blob) in Blobs.all + Blobs.cutouts {
            XCTAssertNotNil(Blobs.image(name), "\(name) has no image in the bundle")
            XCTAssertEqual(blob.soft.count, 2)
        }
    }

    func testBackupRoundTripKeepsGender() throws {
        let a = ModelContext(try makeContainer())
        let note = "Met Rae at a book club. She is great."
        let p = PeopleStore.createPerson(Capture.parsePerson(note, people: []), note: note, in: a)
        let file = try BackupFile.read(JSONEncoder().encode(BackupFile(people: [p])))
        XCTAssertEqual(file.people.first?.gender, "female")
        let old = try JSONDecoder().decode(BackupFile.P.self, from: JSONEncoder().encode(file.people[0]).replacingGender())
        XCTAssertNil(old.gender, "files from before the field decode with none")
    }

    func testPhotoIsStoredShrunkAndRemoved() throws {
        let big = UIGraphicsImageRenderer(size: CGSize(width: 2000, height: 1000)).image { c in UIColor.red.setFill(); c.fill(CGRect(x: 0, y: 0, width: 2000, height: 1000)) }
        XCTAssertTrue(PhotoStore.save(try XCTUnwrap(big.pngData()), id: "photo-test"))
        let shown = try XCTUnwrap(Blobs.registry.photos["photo-test"])
        XCTAssertEqual(Swift.max(shown.size.width, shown.size.height), 512)
        XCTAssertNotNil(PhotoStore.data("photo-test"))
        XCTAssertFalse(PhotoStore.save(Data("not an image".utf8), id: "photo-bad"))
        PhotoStore.remove("photo-test")
        XCTAssertNil(Blobs.registry.photos["photo-test"]); XCTAssertNil(PhotoStore.data("photo-test"))
    }
}

private extension Data {
    func replacingGender() -> Data {
        var obj = try! JSONSerialization.jsonObject(with: self) as! [String: Any]
        obj["gender"] = nil
        return try! JSONSerialization.data(withJSONObject: obj)
    }
}
