import XCTest
@testable import CafeMode

/// 앱을 새 판으로 바꿔도, 전에 저장한 설정과 기록을 그대로 읽는지 본다.
/// 여기 적힌 이름과 값은 이미 쓰는 사람의 맥에 들어 있다. 이 시험이 깨지면 시험이 아니라 코드를 되돌려야 한다.
final class StoredTests: XCTestCase {
    private let visit = #"{"counter":14,"drinks":[100,1900],"hasReminded":true,"seenAt":1900,"startedAt":100,"wattHours":4}"#
    private let face = #"{"prints":[{"numbers":[0.6,0.8],"version":7}]}"#

    /// 시험을 돌리는 프로그램(xctest)의 설정을 쓰므로 앱의 설정은 그대로다.
    /// 그 설정은 하나뿐이라, 시험을 나란히 돌려도 서로 지우지 않게 한 시험에서 차례로 본다.
    @MainActor
    func testSettings() async {
        defer { store([:]) }

        // 처음 켠 맥
        store([:])
        XCTAssertEqual(AppDelegate().message, "금방 돌아올게요")
        XCTAssertFalse(AppDelegate().hasOpened)
        XCTAssertEqual(BuddyChoice.current, BuddyChoice(id: "dot/dot", mix: .none))
        XCTAssertEqual(CafeTab(meter: { nil }, isAway: { false }).remindAfter, 7200)
        XCTAssertEqual(FanWatch(read: { [] }, isAway: { false }, list: { "" }).level, .normal)

        // 쓰던 맥
        store([
            "message": "화장실 다녀올게요", "opened": true, "face": "cafe/mug", "faceMix": "family",
            "fanLevel": "off", "fanLevelBefore": "quietPlace", "guardsSpeaker": false, "holdsSpeaker": true,
            "drinkReminder": 5400.0, "visit": Data(visit.utf8),
        ])
        XCTAssertEqual(AppDelegate().message, "화장실 다녀올게요")
        XCTAssertTrue(AppDelegate().hasOpened)
        XCTAssertEqual(BuddyChoice.current, BuddyChoice(id: "cafe/mug", mix: .family))
        let tab = CafeTab(meter: { nil }, isAway: { false })
        XCTAssertEqual(tab.remindAfter, 5400)
        XCTAssertEqual(tab.visit?.wattHours, 4)
        // 내장 스피커가 없는 맥에서는 볼 것이 없다. 만들기만 하면 소리는 건드리지 않는다.
        if let speaker = SpeakerGuard() {
            XCTAssertFalse(speaker.isOn)
            XCTAssertTrue(speaker.rules.isHolding)
        }
        let fans = FanWatch(read: { [] }, isAway: { false }, list: { "" })
        XCTAssertEqual(fans.level, .off)
        fans.isOn = true
        XCTAssertEqual(fans.level, .quietPlace)

        // 팬 알림을 거듭 꺼도 전에 고른 기준을 잊지 않는다.
        fans.level = .noisyPlace
        fans.isOn = false
        fans.isOn = false
        XCTAssertEqual(fans.level, .off)
        fans.isOn = true
        XCTAssertEqual(fans.level, .noisyPlace)

        await fineForNow()
    }

    /// "아직 괜찮아요"를 누르면 기준이 들은 소리보다 조금 위로 올라간다.
    @MainActor
    private func fineForNow() async {
        store([:])
        var effort = 0.4
        let fans = FanWatch(read: { [Fan(now: effort * 100, slowest: 0, fastest: 100)] }, isAway: { false }, list: { "" })
        fans.choose(.normal)
        XCTAssertNil(fans.raisedLimit)

        // 미리 보기에서는 바뀌지 않는다.
        await fans.tell()
        fans.notice?.pressedOther()
        XCTAssertNil(fans.raisedLimit)

        await fans.tell(heard: 0.4)
        fans.notice?.pressedOther()
        XCTAssertEqual(fans.raisedLimit ?? 0, 0.45, accuracy: 0.001)

        // 껐다 켜도 남고, 앱을 다시 켜도 남는다.
        fans.isOn = false
        XCTAssertNil(fans.raisedLimit)
        fans.isOn = true
        XCTAssertEqual(FanWatch(read: { [] }, isAway: { false }, list: { "" }).raisedLimit ?? 0, 0.45, accuracy: 0.001)

        // 끝까지 올리면 더 올리지 못한다.
        effort = 1
        await fans.tell(heard: 1)
        fans.notice?.pressedOther()
        XCTAssertEqual(fans.raisedLimit, FanRules.highest)

        fans.choose(.normal)
        XCTAssertNil(fans.raisedLimit)
        fans.notice?.close()
    }

    func testNamesStay() throws {
        XCTAssertEqual(FanLevel.allCases.map(\.rawValue), ["off", "quietPlace", "normal", "noisyPlace"])
        XCTAssertEqual(BuddyChoice.Mix.allCases.map(\.rawValue), ["none", "family", "all"])
        XCTAssertEqual(try again(Visit.self, visit), visit)
        XCTAssertEqual(try again(OwnerFace.self, face), face)
        XCTAssertTrue(OwnerFace.file.path.hasSuffix("/Library/Application Support/local.cafe-mode/owner-face.json"))
    }

    /// 저장해 둔 것처럼 넣는다. 적지 않은 것은 지운다.
    private func store(_ saved: [String: Any]) {
        let names = [
            "message", "opened", "face", "faceMix", "fanLevel", "fanLevelBefore", "guardsSpeaker", "holdsSpeaker", "drinkReminder", "visit",
        ]
        for name in names { UserDefaults.standard.set(saved[name], forKey: name) }
    }

    /// 읽어서 그대로 다시 적는다. 이름이 하나라도 바뀌면 읽지 못하거나 다르게 적힌다.
    private func again<T: Codable>(_ type: T.Type, _ text: String) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return String(decoding: try encoder.encode(JSONDecoder().decode(type, from: Data(text.utf8))), as: UTF8.self)
    }
}
