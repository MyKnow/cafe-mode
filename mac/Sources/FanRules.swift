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
        case .quietPlace: 0.2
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

    private var loudSince: TimeInterval?
    private var calmSince: TimeInterval?
    private var hasTold = false

    /// 팬을 읽을 때마다 부른다. 지금 알려야 하면 true이다.
    mutating func saw(_ effort: Double, limit: Double, at now: TimeInterval) -> Bool {
        if effort < limit - Self.gap {
            let since = calmSince ?? now
            calmSince = since
            if now - since >= Self.calmFor { hasTold = false }
        } else {
            calmSince = nil
        }
        guard effort >= limit else { loudSince = nil; return false }
        let since = loudSince ?? now
        loudSince = since
        guard !hasTold, now - since >= Self.loudFor else { return false }
        hasTold = true
        return true
    }

    /// 자리를 비운 동안은 세지 않는다. 돌아왔을 때 처음부터 다시 센다.
    mutating func pause() {
        loudSince = nil
        calmSince = nil
    }
}

/// CPU를 많이 쓰는 프로그램. 크롬처럼 여러 개로 나뉘어 도는 것은 하나로 묶는다.
struct BusyProgram: Equatable {
    var name: String
    /// 코어 하나를 다 쓰면 100이다.
    var cpu: Double
    /// 이 사용자가 켠 것만 조용히 시킬 수 있다.
    var mine: [Int32: String]

    /// `ps -Axo pid=,uid=,pcpu=,comm=`의 결과를 읽어 가장 바쁜 프로그램을 찾는다.
    static func busiest(in list: String, user: UInt32, except own: Int32, atLeast least: Double = 40) -> BusyProgram? {
        var programs: [String: BusyProgram] = [:]
        for line in list.split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
            guard parts.count == 4, let pid = Int32(parts[0]), let uid = UInt32(parts[1]), let cpu = Double(parts[2]), pid != own else { continue }
            let path = parts[3].trimmingCharacters(in: .whitespaces)
            var program = programs[name(of: path)] ?? BusyProgram(name: name(of: path), cpu: 0, mine: [:])
            program.cpu += cpu
            if uid == user { program.mine[pid] = path }
            programs[program.name] = program
        }
        return programs.values.filter { $0.cpu >= least }.max { $0.cpu < $1.cpu }
    }

    /// 앱 안에서 도는 것은 가장 바깥 앱의 이름으로 부른다.
    private static func name(of path: String) -> String {
        let parts = path.split(separator: "/")
        if let app = parts.first(where: { $0.hasSuffix(".app") }) { return String(app.dropLast(4)) }
        return parts.last.map(String.init) ?? path
    }
}
