import Foundation

/// 카페에 한 번 앉아 있는 동안의 기록. 음료를 주문했다고 누르면 시작한다.
struct Visit: Codable, Equatable {
    /// 1kWh에 몇 원인지. 한전의 가게용(일반용 갑, 저압) 요금은 철마다 90~130원쯤이고, 세금과 부담금을 더해 어림했다.
    static let wonPerKWh = 150.0
    /// 이만큼(초) 맥을 덮어 두었으면 카페를 떠난 것으로 본다.
    static let longestGap: TimeInterval = 3 * 3600
    /// 맥북 충전기가 낼 수 있는 가장 큰 힘(W)보다 넉넉하게 잡았다. 이보다 많이 늘었으면 잘못 읽은 것이다.
    static let mostWatts = 300.0

    let startedAt: Date
    private(set) var drinks: [Date]
    /// 콘센트에서 가져온 전기(Wh). 읽지 못하는 맥이면 nil이다.
    private(set) var wattHours: Double?
    private var counter: Double?
    private var seenAt: Date
    private var hasReminded = false

    init(at now: Date, counter: Double?) {
        startedAt = now
        drinks = [now]
        seenAt = now
        self.counter = counter
        wattHours = counter == nil ? nil : 0
    }

    var won: Double? { wattHours.map { $0 / 1000 * Self.wonPerKWh } }

    mutating func order(at now: Date) {
        drinks.append(now)
        hasReminded = false
    }

    /// 너무 오래 덮여 있었으면 true. 그때는 이 기록을 끝낸다.
    func isOver(at now: Date) -> Bool { now.timeIntervalSince(seenAt) > Self.longestGap }

    /// counter는 맥이 켜진 뒤로 콘센트에서 가져온 전기를 모두 더한 값(Wh)이다. 맥을 껐다 켜면 0부터 다시 센다.
    mutating func measure(_ new: Double?, at now: Date) {
        defer { seenAt = now }
        guard let new else { return }
        defer { counter = new }
        guard let counter, new >= counter else { return }
        // 값이 1분에 한 번 바뀌므로 그만큼은 봐준다.
        let hours = (now.timeIntervalSince(seenAt) + 60) / 3600
        if new - counter <= Self.mostWatts * hours { wattHours = (wattHours ?? 0) + new - counter }
    }

    /// 마지막 음료를 시킨 지 오래됐으면 한 번만 true이다.
    mutating func shouldRemind(after limit: TimeInterval, at now: Date) -> Bool {
        guard !hasReminded, let last = drinks.last, now.timeIntervalSince(last) >= limit else { return false }
        hasReminded = true
        return true
    }
}
