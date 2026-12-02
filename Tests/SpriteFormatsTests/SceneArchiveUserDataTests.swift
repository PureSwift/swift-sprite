import Foundation
import Testing
import SpriteCore
import SpriteGraph
@testable import SpriteFormats

@Suite struct SceneArchiveUserDataTests {

    @MainActor @Test(arguments: ["sks", "xml"])
    func restoresUserData(format: String) throws {
        let archive = try SpriteKitSceneArchive.decode(Data(contentsOf: Fixtures.url("UserData/userdata." + format)))
        let scene = try #require(archive.makeNode() as? Scene)
        #expect(scene.userData == ["timeLimit": 45])
        #expect(scene.userData?["timeLimit"]?.intValue == 45)

        let fish = try #require(scene.childNode(withName: "fish")?.userData)
        #expect(fish["active"] == false && fish["caught"] == true)
        #expect(fish["life"]?.intValue == 10 && fish["speed"]?.floatValue == 4.5 && fish["speed"]?.intValue == nil)
        #expect(fish["kind"]?.stringValue == "piranha")
        // Colors keep the components of their own color space.
        #expect(fish["tint"]?.colorValue == Color(red: 1, green: 0.5, blue: 0.25, alpha: 0.75))
        #expect(fish["shade"]?.colorValue == Color(red: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        #expect(fish["bytes"]?.dataValue == [1, 2, 255])
        #expect(fish["path"] == [1, "two", ["three": 3]])
        #expect(fish["limits"] == ["low": -2, "high": 2.5, "named": "mutable"])
        // Values user data doesn't hold are left out and noted.
        #expect(fish["when"] == nil && fish["gaps"] == [1])
        #expect(fish.count == 11)
        let notes = archive.diagnostics.filter { $0.contains("userData") }.map { String($0.drop { $0 != ":" }.dropFirst(2)) }
        #expect(Set(notes) == [
            "userData entry when (NSDate) is not imported.",
            "userData entry gaps.0 (NSNull) is not imported.",
            "userData entry ? (key that isn't a string) is not imported.",
        ])

        // An empty dictionary stays empty, and a node without one has none.
        #expect(scene.childNode(withName: "empty")?.userData == [:])
        #expect(scene.childNode(withName: "plain")?.userData == nil)
    }

    @Test func valuesConvert() {
        let flag: UserDataValue = true
        #expect(flag.boolValue == true && flag.intValue == 1 && flag.stringValue == nil)
        let number: UserDataValue = 2.5
        #expect(number.boolValue == true && number.intValue == nil && number.doubleValue == 2.5)
        #expect(UserDataValue.number(1e300).intValue == nil)
        let nested: UserDataValue = ["list": [1, "a"]]
        #expect(nested.dictionaryValue?["list"]?.arrayValue?.count == 2)
    }
}
