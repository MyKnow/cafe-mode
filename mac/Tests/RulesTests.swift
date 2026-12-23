import XCTest
@testable import CafeMode

final class RulesTests: XCTestCase {
    func testTouchStartsOneCountdownThatCannotBeExtended() {
        var rules = AwayRules(startedAt: 100)
        XCTAssertFalse(rules.shouldLock(at: 160))
        XCTAssertTrue(rules.touched(at: 160))
        XCTAssertFalse(rules.touched(at: 170), "계속 만져도 다시 시작하지 않는다")
        XCTAssertFalse(rules.shouldLock(at: 174.9))
        XCTAssertTrue(rules.shouldLock(at: 175))
    }

    func testOwnersHandLeavingIsNotATouch() {
        var rules = AwayRules(startedAt: 100)
        XCTAssertFalse(rules.touched(at: 101))
        XCTAssertNil(rules.lockAt)
        XCTAssertTrue(rules.touched(at: 103))
    }

    func testLocksAfterTheLongestTimeEvenIfNobodyTouches() {
        let rules = AwayRules(startedAt: 100)
        XCTAssertFalse(rules.shouldLock(at: 100 + 29 * 60))
        XCTAssertTrue(rules.shouldLock(at: 100 + 30 * 60))
    }

    func testNewNearFaceIsWatchedCloselyButNotForever() {
        var pace = Pace()
        XCTAssertEqual(pace.rest(afterNearFace: false, at: 100), Pace.calm)
        XCTAssertEqual(pace.rest(afterNearFace: true, at: 101), 0)
        XCTAssertEqual(pace.rest(afterNearFace: true, at: 103.9), 0)
        XCTAssertEqual(pace.rest(afterNearFace: true, at: 104.1), Pace.calm, "앞에 계속 앉아 있는 사람 때문에 배터리를 쓰지 않는다")
        XCTAssertEqual(pace.rest(afterNearFace: false, at: 105), Pace.calm)
        XCTAssertEqual(pace.rest(afterNearFace: true, at: 106), 0, "자리를 떴다가 돌아오면 다시 자주 본다")
    }

    func testCameraLeftIsScreenRightAndUpIsUp() {
        let people = Person.from(faces: [CGRect(x: 0.1, y: 0.7, width: 0.1, height: 0.2)], bodies: [])
        XCTAssertEqual(people.count, 1)
        XCTAssertEqual(people[0].x, 0.85, accuracy: 1e-9)
        XCTAssertEqual(people[0].y, 0.2, accuracy: 1e-9)
        XCTAssertEqual(people[0].size, 0.26, accuracy: 1e-9)
    }

    func testBodyOfAKnownFaceIsNotCountedTwice() {
        let face = CGRect(x: 0.45, y: 0.6, width: 0.1, height: 0.15)
        let same = CGRect(x: 0.35, y: 0.1, width: 0.3, height: 0.65)
        let other = CGRect(x: 0.0, y: 0.1, width: 0.2, height: 0.5)
        let people = Person.from(faces: [face], bodies: [same, other])
        XCTAssertEqual(people.count, 2)
        XCTAssertEqual(people[1].x, 0.9, accuracy: 1e-9)
        XCTAssertEqual(people[1].y, 0.5, accuracy: 1e-9, "머리는 상반신 위쪽에 있다")
        XCTAssertEqual(people[1].size, 0.2, accuracy: 1e-9)
    }
}
