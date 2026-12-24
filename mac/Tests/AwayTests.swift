import XCTest
@testable import CafeMode

final class AwayRulesTests: XCTestCase {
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
}

final class LeavingRulesTests: XCTestCase {
    /// 1초에 여덟 번 보는 카메라를 흉내 낸다. 떠났다고 본 시각을 돌려준다.
    private func watch(_ rules: inout LeavingRules, _ from: TimeInterval, _ to: TimeInterval, likeness: Float? = nil, seatTaken: Bool = false) -> TimeInterval? {
        for time in stride(from: from, to: to, by: 0.125) {
            rules.saw(likeness: likeness, seatTaken: seatTaken, at: time)
            if rules.hasLeft(at: time) { return time }
        }
        return nil
    }

    func testStaysOpenWhileTheOwnerSits() {
        var rules = LeavingRules(startedAt: 100)
        XCTAssertNil(watch(&rules, 100.7, 160, likeness: 0.94, seatTaken: true))
        XCTAssertNil(watch(&rules, 160, 190, seatTaken: true), "고개를 숙이고 짐을 챙긴다")
        XCTAssertNil(watch(&rules, 190, 200, likeness: 0.80, seatTaken: true), "어두워서 점수가 낮은 주인")
    }

    func testCoversOneSecondAfterTheOwnerLeaves() throws {
        var rules = LeavingRules(startedAt: 100)
        XCTAssertNil(watch(&rules, 100, 110, likeness: 0.94, seatTaken: true))
        XCTAssertEqual(try XCTUnwrap(watch(&rules, 110, 120)), 111, accuracy: 0.13)
    }

    func testCoversWhenSomebodyElseTakesTheSeat() {
        var rules = LeavingRules(startedAt: 100)
        XCTAssertNil(watch(&rules, 100, 110, likeness: 0.94, seatTaken: true))
        XCTAssertNotNil(watch(&rules, 110, 112, likeness: 0.4, seatTaken: true))
    }

    func testCoversEvenIfTheCameraShowsNothing() {
        let rules = LeavingRules(startedAt: 100)
        XCTAssertFalse(rules.hasLeft(at: 103.9))
        XCTAssertTrue(rules.hasLeft(at: 104))
    }

    func testCoversWhenTheOwnerLeftBeforeTheCameraWasReady() throws {
        var rules = LeavingRules(startedAt: 100)
        XCTAssertEqual(try XCTUnwrap(watch(&rules, 100.75, 110)), 101.75, accuracy: 0.13)
    }
}
