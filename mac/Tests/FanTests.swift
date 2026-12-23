import XCTest
@testable import CafeMode

final class FanTests: XCTestCase {
    /// 3초마다 읽는 것을 흉내 낸다. 알린 시각을 모두 돌려준다.
    private func told(_ rules: inout FanRules, _ from: Int, _ to: Int, _ effort: (Int) -> Double) -> [Int] {
        stride(from: from, to: to, by: 3).filter { rules.saw(effort($0), limit: 0.35, at: TimeInterval($0)) }
    }

    func testTellsOnceWhenItStaysLoud() {
        var rules = FanRules()
        XCTAssertEqual(told(&rules, 0, 3600) { _ in 0.6 }, [12])
    }

    func testAShortBurstIsNotTold() {
        var rules = FanRules()
        XCTAssertEqual(told(&rules, 0, 600) { $0 % 60 < 9 ? 0.6 : 0.1 }, [])
    }

    func testWobblingAroundTheLimitIsToldOnce() {
        var rules = FanRules()
        XCTAssertEqual(told(&rules, 0, 3600) { $0 % 120 < 60 ? 0.4 : 0.3 }.count, 1)
    }

    func testTellsAgainAfterItWasCalm() {
        var rules = FanRules()
        XCTAssertEqual(told(&rules, 0, 60) { _ in 0.6 }.count, 1)
        XCTAssertEqual(told(&rules, 60, 120) { _ in 0.1 }.count, 0)
        XCTAssertEqual(told(&rules, 120, 180) { _ in 0.6 }.count, 1)
    }

    func testEffort() {
        XCTAssertEqual(Fan(now: 2317, slowest: 2317, fastest: 7826).effort, 0)
        XCTAssertEqual(Fan(now: 0, slowest: 2317, fastest: 7826).effort, 0, "멈춘 팬")
        XCTAssertEqual(Fan(now: 9000, slowest: 2317, fastest: 7826).effort, 1)
        XCTAssertEqual(Fan(now: 100, slowest: 0, fastest: 0).effort, 0)
    }

    func testHelpersCountAsOneApp() {
        let list = """
          178    88  60.0 /System/Library/WindowServer
          501   501  30.5 /Applications/Google Chrome.app/Contents/MacOS/Google Chrome
          502   501  45.0 /Applications/Google Chrome.app/Contents/Frameworks/X.framework/Helpers/Google Chrome Helper.app/Contents/MacOS/Google Chrome Helper
          600   501  70.0 /opt/homebrew/bin/node
          777   501 400.0 /me/CafeMode
        """
        let busy = BusyProgram.busiest(in: list, user: 501, except: 777)
        XCTAssertEqual(busy?.name, "Google Chrome")
        XCTAssertEqual(busy?.cpu, 75.5)
        XCTAssertEqual(busy.map { Set($0.mine.keys) }, [501, 502])
        XCTAssertNil(BusyProgram.busiest(in: list, user: 501, except: 777, atLeast: 80))
        XCTAssertEqual(BusyProgram.busiest(in: "178 88 90.0 /x/WindowServer", user: 501, except: 1)?.mine, [:])
    }
}
