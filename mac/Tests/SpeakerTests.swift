import XCTest
@testable import CafeMode

final class SpeakerTests: XCTestCase {
    func testMutesBeforehandAndTellsWhenItDrops() {
        var rules = SpeakerRules()
        XCTAssertEqual(rules.outputChanged(to: .earphones, speakerMuted: false), .mute)
        XCTAssertNil(rules.muteChanged(to: true), "우리가 막은 것")
        XCTAssertEqual(rules.outputChanged(to: .speaker, speakerMuted: true), .tell)
        XCTAssertNil(rules.outputChanged(to: .speaker, speakerMuted: true), "같은 말을 두 번 하지 않는다")
        XCTAssertEqual(rules.outputChanged(to: .earphones, speakerMuted: true), .hide)
        XCTAssertEqual(rules.outputChanged(to: .speaker, speakerMuted: true), .tell)
        XCTAssertEqual(rules.release(), .unmute)
        XCTAssertNil(rules.release())
    }

    func testLeavesASpeakerTheOwnerMuted() {
        var rules = SpeakerRules()
        XCTAssertNil(rules.outputChanged(to: .earphones, speakerMuted: true))
        XCTAssertNil(rules.outputChanged(to: .speaker, speakerMuted: true))
        XCTAssertNil(rules.release())
    }

    func testVolumeKeyEndsIt() {
        var rules = SpeakerRules()
        _ = rules.outputChanged(to: .earphones, speakerMuted: false)
        _ = rules.outputChanged(to: .speaker, speakerMuted: true)
        XCTAssertEqual(rules.muteChanged(to: false), .hide)
        XCTAssertFalse(rules.isHolding)
        XCTAssertEqual(rules.outputChanged(to: .earphones, speakerMuted: false), .mute, "다시 끼면 다시 막는다")
    }

    func testOwnerMayUnmuteWhileWearingEarphones() {
        var rules = SpeakerRules()
        _ = rules.outputChanged(to: .earphones, speakerMuted: false)
        _ = rules.muteChanged(to: false)
        XCTAssertNil(rules.outputChanged(to: .earphones, speakerMuted: false))
        XCTAssertNil(rules.outputChanged(to: .speaker, speakerMuted: false))
    }

    func testSwitchingOffAndOnGuardsAgain() {
        var rules = SpeakerRules()
        _ = rules.outputChanged(to: .earphones, speakerMuted: false)
        XCTAssertEqual(rules.release(), .unmute)
        XCTAssertEqual(rules.outputChanged(to: .earphones, speakerMuted: false), .mute, "이어폰은 그대로 끼고 있다")
    }

    func testTakesOverAfterACrash() {
        var rules = SpeakerRules(isHolding: true)
        XCTAssertEqual(rules.outputChanged(to: .speaker, speakerMuted: true), .tell)
        var gone = SpeakerRules(isHolding: true)
        XCTAssertNil(gone.outputChanged(to: .speaker, speakerMuted: false), "그사이 주인이 켰다")
        XCTAssertFalse(gone.isHolding)
    }

    func testPassingThroughAMonitorStillTells() {
        var rules = SpeakerRules()
        _ = rules.outputChanged(to: .earphones, speakerMuted: false)
        XCTAssertNil(rules.outputChanged(to: .other, speakerMuted: true))
        XCTAssertEqual(rules.outputChanged(to: .speaker, speakerMuted: true), .tell)
    }
}
