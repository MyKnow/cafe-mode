import XCTest
@testable import CafeMode

final class SettingsTests: XCTestCase {
    func testMessage() {
        XCTAssertEqual(Message.clean("  화장실 다녀올게요\n"), "화장실 다녀올게요")
        XCTAssertEqual(Message.clean("   "), Message.standard)
        XCTAssertEqual(Message.clean(String(repeating: "가", count: 60)).count, Message.longest)
    }

    func testFaceHint() {
        XCTAssertTrue(SettingsState(hasFace: true, hasFaceFile: true).faceHint.contains("얼굴로 열려요"))
        XCTAssertTrue(SettingsState(hasFaceFile: true).faceHint.contains("다시 등록"))
        XCTAssertTrue(SettingsState(canUseFace: false).faceHint.contains("열 수 없어요"))
    }
}
