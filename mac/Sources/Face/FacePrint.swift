/// 얼굴의 특징을 나타내는 숫자 묶음. 카메라 영상에서 이것만 뽑고 사진은 남기지 않는다.
struct FacePrint: Codable, Equatable {
    let numbers: [Float]
    /// 특징을 뽑은 방식의 번호. macOS가 바뀌어 번호가 달라지면 예전 것과 비교할 수 없다.
    let version: Int

    init(numbers: [Float], version: Int) {
        let length = numbers.reduce(0) { $0 + $1 * $1 }.squareRoot()
        self.numbers = length > 0 ? numbers.map { $0 / length } : numbers
        self.version = version
    }

    /// 똑같으면 1이고, 남이면 보통 0.6 안팎이다.
    func likeness(to other: FacePrint) -> Float {
        guard version == other.version, numbers.count == other.numbers.count else { return 0 }
        return zip(numbers, other.numbers).reduce(0) { $0 + $1.0 * $1.1 }
    }
}

/// 비교할 수 있을 만큼 가까이 있는 얼굴
struct NearFace {
    /// 얼굴 너비가 영상 너비의 이만큼은 되어야 비교한다. 대략 1미터 안쪽이다.
    static let narrowest = 0.09

    var print: FacePrint
    /// 고개를 돌린 각도(도). 거울로 볼 때 왼쪽을 보면 +, 오른쪽을 보면 -이다.
    var turn: Double
    /// 고개를 숙이면 +, 들면 -인 각도(도)
    var nod: Double
    /// 영상 너비에서 얼굴이 차지하는 비율
    var width: Double
}
