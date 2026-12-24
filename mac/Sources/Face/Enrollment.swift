/// 얼굴 등록이 얼마나 됐는지. 정면을 먼저 담고, 고개를 조금씩 돌린 네 방향을 하나씩 더 담는다.
struct Enrollment {
    /// 거울로 볼 때의 방향
    enum Side: CaseIterable { case left, up, right, down }
    enum Step: Equatable { case findFace, comeCloser, lookStraight, turnHead, someoneElse, done }

    private(set) var front: NearFace?
    private(set) var sides: [Side: FacePrint] = [:]
    private var steady: [NearFace] = []

    private var isComplete: Bool { front != nil && sides.count == Side.allCases.count }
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
