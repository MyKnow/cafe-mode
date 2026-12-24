import Foundation
import os

/// 얼굴로 여는 데 걸린 시간을 맥의 시스템 기록에 한 줄 남긴다. 오래 걸렸을 때 까닭을 찾는 데 쓴다.
/// 사진이나 얼굴 특징은 들어가지 않는다.
struct OpeningLog {
    /// 가까운 얼굴이 나타난 뒤로 본 것들
    private var sights: [(at: TimeInterval, width: Double, turn: Double, likeness: Float)] = []

    /// 카메라로 볼 때마다 가장 가까운 얼굴을 적는다. 얼굴이 사라지면 처음부터 다시 적는다.
    mutating func saw(_ face: NearFace?, owner: OwnerFace?, at now: TimeInterval) {
        guard let owner, let face else { return sights = [] }
        sights.append((now, face.width, face.turn, owner.likeness(to: face)))
        // 얼굴이 언제 나타났는지 알아야 하므로 처음 것은 남긴다. 그래서 길어지면 처음 것과 다음 것 사이가 빈다.
        if sights.count > 40 { sights.remove(at: 1) }
    }

    /// 숫자 넷은 차례로 몇 초 전, 얼굴 너비(%), 고개 방향(도), 닮은 점수이다.
    func write(openedAt now: TimeInterval, coveredAt: TimeInterval) {
        let steps = sights.map { String(format: "%.2f %.0f %.0f %.0f", now - $0.at, $0.width * 100, $0.turn, $0.likeness * 100) }
        let seenAt = sights.first?.at ?? now
        Logger(subsystem: "local.cafe-mode", category: "face").notice(
            "얼굴이 나타난 지 \(now - seenAt, format: .fixed(precision: 2))초 만에 열림, 덮은 지 \(now - coveredAt, format: .fixed(precision: 2))초 | \(steps.joined(separator: " | "), privacy: .public)"
        )
    }
}
