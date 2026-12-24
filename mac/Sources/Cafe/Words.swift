import Foundation

/// 시간과 돈을 읽기 쉬운 말로 바꾼다. 패널, 알림, 영수증에 쓴다.
enum Words {
    static func time(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        return minutes < 60 ? "\(minutes)분" : minutes % 60 == 0 ? "\(minutes / 60)시간" : "\(minutes / 60)시간 \(minutes % 60)분"
    }

    static func won(_ amount: Double) -> String { amount < 1 ? "1원 미만" : "\(Int(amount.rounded()).formatted())원" }

    /// 4,500원짜리 커피 한 잔 값으로 이 맥을 얼마나 더 쓸 수 있는지. 전기를 거의 안 썼으면 말하지 않는다.
    static func coffee(_ visit: Visit, at now: Date) -> String? {
        let hours = now.timeIntervalSince(visit.startedAt) / 3600
        guard let won = visit.won, won >= 0.5, hours >= 0.05 else { return nil }
        let left = 4500 / (won / hours)
        return left >= 48 ? "\(Int(left / 24).formatted())일" : "\(Int(left))시간"
    }
}
