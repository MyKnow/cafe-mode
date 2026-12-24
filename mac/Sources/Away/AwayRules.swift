import Foundation

/// 언제 진짜로 잠글지 정하는 규칙. 시각은 초 단위이고 밖에서 넣어 준다.
struct AwayRules {
    /// 덮은 직후에는 손을 떼는 움직임을 남이 만진 것으로 치지 않는다.
    static let settling: TimeInterval = 3
    /// 누가 만진 뒤 주인이 확인될 때까지 기다리는 시간
    static let patience: TimeInterval = 15
    /// 이 화면으로 버티는 가장 긴 시간. 잠깐 자리를 비울 때 쓰는 기능이라 오래 열어 두지 않는다.
    static let longest: TimeInterval = 30 * 60
    /// 체험할 때 저절로 걷히기까지의 시간
    static let trial: TimeInterval = 30
    /// 얼굴로 열린 뒤, 아무것도 누르지 않고 다시 자리를 뜨는지 지켜보는 시간
    static let afterOpening: TimeInterval = 60

    let startedAt: TimeInterval
    private(set) var lockAt: TimeInterval?

    init(startedAt: TimeInterval) {
        self.startedAt = startedAt
    }

    /// 처음 만진 순간에만 true를 돌려준다. 계속 만져도 남은 시간은 늘어나지 않는다.
    mutating func touched(at now: TimeInterval) -> Bool {
        guard lockAt == nil, now >= startedAt + Self.settling else { return false }
        lockAt = now + Self.patience
        return true
    }

    func shouldLock(at now: TimeInterval) -> Bool {
        now >= startedAt + Self.longest || now >= lockAt ?? .infinity
    }
}

/// 주인이 자리를 떴는지 정하는 규칙. 앉아 있는 동안은 덮지 않고, 뜨면 덮는다.
struct LeavingRules {
    /// 앞자리에 주인이 이만큼(초) 안 보이면 떠난 것으로 본다.
    static let gone: TimeInterval = 1
    /// 카메라가 켜지기를 이만큼(초)까지 기다린다. 그래도 아무것도 못 보면 덮는 쪽이 안전하다.
    static let warmUp: TimeInterval = 4
    /// 이보다 덜 닮은 얼굴이 화면을 보고 있으면 남이 앉은 것이다. 주인은 옆을 봐도 0.83 아래로 내려가지 않았다.
    static let stranger: Float = 0.75

    private var presentAt: TimeInterval
    private var hasSeen = false

    init(startedAt: TimeInterval) {
        presentAt = startedAt + Self.warmUp - Self.gone
    }

    /// 고개를 숙이고 짐을 챙기면 얼굴이 안 보인다. 그래도 앞자리에 사람이 있으면 아직 주인으로 본다.
    mutating func saw(likeness: Float?, seatTaken: Bool, at now: TimeInterval) {
        if !hasSeen { presentAt = min(presentAt, now) }
        hasSeen = true
        if likeness.map({ $0 >= Self.stranger }) ?? seatTaken { presentAt = now }
    }

    func hasLeft(at now: TimeInterval) -> Bool {
        now - presentAt >= Self.gone
    }
}
