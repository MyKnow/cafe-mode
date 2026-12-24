import Foundation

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
