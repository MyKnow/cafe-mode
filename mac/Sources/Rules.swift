import Foundation

/// 언제 진짜로 잠글지 정하는 규칙. 시각은 초 단위이고 밖에서 넣어 준다.
struct AwayRules {
    /// 덮은 직후에는 손을 떼는 움직임을 남이 만진 것으로 치지 않는다.
    static let settling: TimeInterval = 3
    /// 누가 만진 뒤 주인이 확인될 때까지 기다리는 시간
    static let patience: TimeInterval = 15
    /// 이 화면으로 버티는 가장 긴 시간. 잠깐 자리를 비울 때 쓰는 기능이라 오래 열어 두지 않는다.
    static let longest: TimeInterval = 30 * 60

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

/// 언제 얼굴로 열지 정하는 규칙. 주인이 떠난 뒤에 덮으므로, 주인이 보이면 기다리지 않고 연다.
struct FaceRules {
    /// 볼 때마다 점수가 기준(OwnerFace.same)을 넘은 만큼 확신이 쌓이고 모자란 만큼 줄어든다. 이만큼 쌓이면 연다.
    /// 0.89점보다 높으면 한 번에 차고, 0.86점이면 일곱 번 만에 찬다. 기준을 오르내리는 닮은 남은 좀처럼 채우지 못한다.
    static let enough: Float = 0.035

    private var sureness: Float = 0

    /// 카메라로 한 번 볼 때마다 부른다. 이제 열어도 되면 true이다.
    /// likeness는 화면을 보고 있는 가까운 얼굴의 점수이고, 그런 얼굴이 없으면 nil이다.
    mutating func saw(likeness: Float?) -> Bool {
        sureness = likeness.map { min(Self.enough, max(0, sureness + $0 - OwnerFace.same)) } ?? 0
        return sureness >= Self.enough
    }
}

/// 카메라를 얼마나 자주 볼지 정하는 규칙
struct Pace {
    /// 1초에 여덟 번이면 걸어가는 사람을 따라가기에 충분하다.
    static let calm: TimeInterval = 0.12
    /// 가까운 얼굴이 나타나면 이만큼(초)은 영상이 올 때마다 본다. 돌아온 주인을 기다리게 하지 않으려는 것이다.
    static let rush: TimeInterval = 3

    private var nearSince: TimeInterval?

    /// 방금 본 결과를 넣으면, 다음에 볼 때까지 쉴 시간을 돌려준다.
    mutating func rest(afterNearFace isNear: Bool, at now: TimeInterval) -> TimeInterval {
        guard isNear else { nearSince = nil; return Self.calm }
        let since = nearSince ?? now
        nearSince = since
        return now - since < Self.rush ? 0 : Self.calm
    }
}

/// 얼굴 등록이 얼마나 됐는지. 정면을 먼저 담고, 고개를 조금씩 돌린 네 방향을 하나씩 더 담는다.
struct Enrollment {
    /// 거울로 볼 때의 방향
    enum Side: CaseIterable { case left, up, right, down }
    enum Step: Equatable { case findFace, comeCloser, lookStraight, turnHead, someoneElse, done }

    private(set) var front: NearFace?
    private(set) var sides: [Side: FacePrint] = [:]
    private var steady: [NearFace] = []

    var isComplete: Bool { front != nil && sides.count == Side.allCases.count }
    var prints: [FacePrint] { [front?.print].compactMap { $0 } + Side.allCases.compactMap { sides[$0] } }

    mutating func add(_ face: NearFace?) -> Step {
        if isComplete { return .done }
        guard let face else { steady = []; return .findFace }
        guard face.width >= 0.12 else { steady = []; return .comeCloser }
        guard let front else {
            guard abs(face.turn) < 12 else { steady = []; return .lookStraight }
            // 흔들리지 않은 정면을 담으려고, 거의 똑같은 얼굴이 세 번 이어질 때까지 기다린다.
            if let last = steady.last, last.print.likeness(to: face.print) < 0.9 { steady = [] }
            steady.append(face)
            if steady.count == 3 { self.front = face }
            return self.front == nil ? .lookStraight : .turnHead
        }
        // 같은 사람은 옆을 봐도 0.83 아래로 내려가지 않았다. 남의 얼굴이 섞이면 그 사람도 열 수 있게 된다.
        guard face.print.likeness(to: front.print) >= 0.8 else { return .someoneElse }
        let nod = face.nod - front.nod
        let reached: [(Side, Bool)] = [(.left, face.turn > 14), (.right, face.turn < -14), (.down, nod > 8), (.up, nod < -8)]
        for (side, isThere) in reached where isThere && sides[side] == nil { sides[side] = face.print }
        return isComplete ? .done : .turnHead
    }
}

/// 카메라로 한 번 본 결과
struct Look {
    var people: [Person] = []
    /// 가까운 얼굴. 얼굴을 비교할 일이 없으면 비어 있다.
    var faces: [NearFace] = []

    /// 노트북 바로 앞자리에 누가 있는지. 고개를 숙이고 짐을 챙길 때처럼 얼굴이 안 보여도 안다.
    var seatIsTaken: Bool {
        people.contains { $0.size >= 0.3 && abs($0.x - 0.5) < 0.3 }
    }
}

/// 화면에서 본 사람 위치. 왼쪽 위가 (0, 0), 오른쪽 아래가 (1, 1)이고 size는 머리 높이의 비율이다.
struct Person: Equatable {
    var x: Double
    var y: Double
    var size: Double

    /// 카메라가 찾은 얼굴과 상반신(왼쪽 아래가 원점)을 화면 위치로 바꾼다.
    /// 카메라는 화면 반대쪽을 보기 때문에 좌우가 뒤집힌다. 옆이나 뒤를 보는 사람은 상반신으로 찾는다.
    static func from(faces: [CGRect], bodies: [CGRect]) -> [Person] {
        let faceless = bodies.filter { body in
            let around = body.insetBy(dx: -body.width * 0.1, dy: -body.height * 0.15)
            return !faces.contains { around.contains(CGPoint(x: $0.midX, y: $0.midY)) }
        }
        return faces.map { Person(x: 1 - $0.midX, y: 1 - $0.midY, size: $0.height * 1.3) }
            + faceless.map { Person(x: 1 - $0.midX, y: 1 - ($0.maxY - $0.height * 0.2), size: $0.height * 0.4) }
    }
}
