import XCTest
@testable import CafeMode

final class SettingsTests: XCTestCase {
    func testMessage() {
        XCTAssertEqual(Message.clean("  화장실 다녀올게요\n"), "화장실 다녀올게요")
        XCTAssertEqual(Message.clean("   "), Message.standard)
        XCTAssertEqual(Message.clean(String(repeating: "가", count: 60)).count, Message.longest)
    }

    func testBuddy() {
        let families = ["a", "b"].map { f in Buddy.Family(id: f, title: f, paper: "#000", items: (1...3).map { Buddy(id: "\(f)/\($0)", title: "") }) }
        XCTAssertEqual(BuddyChoice(id: "b/2").pick(from: families), "b/2")
        XCTAssertEqual(BuddyChoice(id: "b/2").family, "b")
        XCTAssertEqual(BuddyChoice(id: "b/2", mix: .all).pick(from: []), "b/2")
        for _ in 0..<50 { XCTAssertTrue(BuddyChoice(id: "b/2", mix: .family).pick(from: families).hasPrefix("b/")) }
        XCTAssertEqual(Set((0..<300).map { _ in BuddyChoice(id: "b/2", mix: .all).pick(from: families) }).count, 6)
    }

    func testFaceHint() {
        XCTAssertTrue(SettingsState(hasFace: true, hasFaceFile: true).faceHint.contains("얼굴로 열려요"))
        XCTAssertTrue(SettingsState(hasFaceFile: true).faceHint.contains("다시 등록"))
        XCTAssertTrue(SettingsState(canUseFace: false).faceHint.contains("열 수 없어요"))
    }
}
