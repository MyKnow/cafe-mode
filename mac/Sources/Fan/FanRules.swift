import Foundation

/// 팬이 얼마나 시끄러우면 알릴지. 숫자는 가장 느릴 때를 0, 가장 빠를 때를 1로 본 값이다.
enum FanLevel: String, CaseIterable {
    case off, quietPlace, normal, noisyPlace

    var title: String {
        switch self {
        case .off: "알리지 않기"
        case .quietPlace: "조용한 곳 (조금만 커져도)"
        case .normal: "보통 카페"
        case .noisyPlace: "시끄러운 곳 (많이 커지면)"
        }
    }

    var limit: Double? {
        switch self {
        case .off: nil
        case .quietPlace: 0.3
        case .normal: 0.35
        case .noisyPlace: 0.5
        }
    }
}

/// 언제 알릴지 정하는 규칙. 한 번 시끄러워지면 한 번만 알린다.
struct FanRules {
    /// 잠깐 돌다 마는 것은 알리지 않는다.
    static let loudFor: TimeInterval = 10
    /// 이만큼 조용해야 끝난 것으로 보고, 다음에 또 알린다.
    static let calmFor: TimeInterval = 30
    /// 기준 근처에서 오르내릴 때 거듭 알리지 않도록, 기준보다 이만큼 더 내려가야 조용한 것으로 본다.
    static let gap = 0.08
    /// 괜찮다고 하면 들은 소리보다 이만큼 위로 기준을 올린다.
    static let raiseBy = 0.05
    /// 기준은 여기까지만 올린다. 더 올리면 켜 두고도 영영 알리지 않게 된다.
    static let highest = 0.95

    private var loudSince: TimeInterval?
    private var calmSince: TimeInterval?
    private var hasTold = false

    /// 팬을 읽을 때마다 부른다. 지금 알려야 하면 true이다.
    mutating func saw(_ effort: Double, limit: Double, at now: TimeInterval) -> Bool {
        loudSince = effort >= limit ? loudSince ?? now : nil
        calmSince = effort < limit - Self.gap ? calmSince ?? now : nil
        if let calmSince, now - calmSince >= Self.calmFor { hasTold = false }
        guard let loudSince, now - loudSince >= Self.loudFor, !hasTold else { return false }
        hasTold = true
        return true
    }

    /// 자리를 비운 동안은 세지 않는다. 돌아왔을 때 처음부터 다시 센다.
    mutating func pause() {
        loudSince = nil
        calmSince = nil
    }
}
