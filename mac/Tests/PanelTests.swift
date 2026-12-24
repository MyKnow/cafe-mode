import XCTest
@testable import CafeMode

final class PanelTests: XCTestCase {
    func testDrinkEmptiesUntilTheReminder() {
        let start = Date(timeIntervalSince1970: 0), visit = Visit(at: start, counter: 0)
        let half = PanelState.Drink(visit, remindAfter: 7200, at: start.addingTimeInterval(3600))
        XCTAssertEqual(half?.left ?? -1, 0.5, accuracy: 0.001)
        XCTAssertEqual(PanelState.Drink(visit, remindAfter: 7200, at: start.addingTimeInterval(9999))?.left, 0)
        XCTAssertNil(PanelState.Drink(visit, remindAfter: 0, at: start)?.left)
        XCTAssertNil(PanelState.Drink(nil, remindAfter: 7200, at: start))
    }
}
