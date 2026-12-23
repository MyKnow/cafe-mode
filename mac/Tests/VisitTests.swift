import XCTest
@testable import CafeMode

final class VisitTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private func after(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

    func testAddsUpElectricity() throws {
        var visit = Visit(at: start, counter: 180)
        for minute in 1...180 { visit.measure(180 + Double(minute), at: after(Double(minute))) }
        XCTAssertEqual(try XCTUnwrap(visit.wattHours), 180, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(visit.won), 27, accuracy: 0.001)
        XCTAssertEqual(Words.coffee(visit, at: after(180)), "20일")
    }

    func testRestartAndNonsenseAreNotCounted() {
        var visit = Visit(at: start, counter: 180)
        visit.measure(181, at: after(1))
        visit.measure(0.5, at: after(10))
        visit.measure(1.5, at: after(11))
        visit.measure(9000, at: after(12))
        visit.measure(9001, at: after(13))
        XCTAssertEqual(visit.wattHours, 3)
    }

    func testAMacThatCannotTellSaysNothing() {
        var visit = Visit(at: start, counter: nil)
        visit.measure(nil, at: after(60))
        XCTAssertNil(visit.won)
        XCTAssertNil(Words.coffee(visit, at: after(60)))
    }

    func testRemindsOncePerDrink() {
        var visit = Visit(at: start, counter: nil)
        XCTAssertFalse(visit.shouldRemind(after: 7200, at: after(119)))
        XCTAssertTrue(visit.shouldRemind(after: 7200, at: after(120)))
        XCTAssertFalse(visit.shouldRemind(after: 7200, at: after(200)))
        visit.order(at: after(200))
        XCTAssertFalse(visit.shouldRemind(after: 7200, at: after(310)))
        XCTAssertTrue(visit.shouldRemind(after: 7200, at: after(320)))
    }

    func testEndsAfterALongSleep() {
        var visit = Visit(at: start, counter: 1)
        visit.measure(1, at: after(170))
        XCTAssertFalse(visit.isOver(at: after(340)))
        XCTAssertTrue(visit.isOver(at: after(360)))
    }

    func testWords() {
        XCTAssertEqual(Words.time(59 * 60), "59분")
        XCTAssertEqual(Words.time(7200), "2시간")
        XCTAssertEqual(Words.time(5400), "1시간 30분")
        XCTAssertEqual(Words.won(0.4), "1원 미만")
        XCTAssertEqual(Words.won(1234.4), "1,234원")
    }

    @MainActor
    func testKeepsTheVisitAndForgetsItWhenLeaving() throws {
        let store = try XCTUnwrap(UserDefaults(suiteName: "local.cafe-mode.tests"))
        defer { store.removePersistentDomain(forName: "local.cafe-mode.tests") }
        var meter = 10.0
        let tab = CafeTab(store: store, meter: { meter }, isAway: { false })
        tab.order(at: start)
        meter = 14
        tab.order(at: after(30))
        let again = CafeTab(store: store, meter: { meter }, isAway: { false })
        XCTAssertEqual(again.visit?.drinks.count, 2)
        XCTAssertEqual(again.visit?.wattHours, 4)
        again.leave()
        XCTAssertNil(CafeTab(store: store, meter: { nil }, isAway: { false }).visit)
    }
}
