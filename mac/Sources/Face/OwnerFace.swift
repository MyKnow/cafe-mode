import Foundation

/// 등록한 주인 얼굴. 특징 숫자만 이 맥의 파일 하나에 두고, 백업에서도 뺀다.
struct OwnerFace: Codable, Equatable {
    /// 이보다 닮아야 주인으로 본다. macOS에 딸려 온 견본 사진의 53명으로 재 보니 두 장 이상 등록한 본인은 0.86보다 높았다.
    /// 가장 닮은 남(어린 남매)은 0.84였지만 움직이며 볼 때는 잠깐씩 0.86까지 올랐다. 그래서 한 번 넘었다고 바로 열지 않는다.
    static let same: Float = 0.855

    var prints: [FacePrint]

    func likeness(to face: NearFace) -> Float {
        prints.map { $0.likeness(to: face.print) }.max() ?? 0
    }

    /// 화면을 보고 있는 얼굴 가운데 가장 닮은 점수. 그런 얼굴이 없으면 nil이다.
    /// 주인이 옆을 보며 지나갈 때 열리지 않도록, 고개를 많이 돌린 얼굴은 뺀다.
    func likeness(in faces: [NearFace]) -> Float? {
        faces.filter { abs($0.turn) < 35 }.map(likeness).max()
    }

    static let file = URL.applicationSupportDirectory.appending(path: "local.cafe-mode/owner-face.json")

    /// 지금 쓸 수 있는 등록 얼굴. macOS가 바뀌어 특징을 뽑는 방식이 달라졌으면 없는 것으로 친다.
    static var current: OwnerFace? {
        load().flatMap { owner in owner.prints.allSatisfy { $0.version == FaceReader.version } ? owner : nil }
    }

    static func load(from file: URL = file) -> OwnerFace? {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(OwnerFace.self, from: $0) }
    }

    func save(to file: URL) throws {
        let files = FileManager.default
        try files.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]
        )
        try JSONEncoder().encode(self).write(to: file, options: .atomic)
        try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        var target = file
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try target.setResourceValues(values)
    }

    static func erase(_ file: URL = file) throws {
        try FileManager.default.removeItem(at: file)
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
