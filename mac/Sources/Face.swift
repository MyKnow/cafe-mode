import Foundation
import Vision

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

/// 맥에 들어 있는 얼굴 비교 기능을 부른다. 사진 앱이 사람을 구분할 때 쓰는 것이다.
/// 애플이 공개한 기능이 아니라서, macOS가 바뀌어 쓸 수 없게 되면 얼굴로 여는 기능만 빠진다.
enum FaceReader {
    private static let kind = NSClassFromString("VNCreateFaceprintRequest") as? VNImageBasedRequest.Type

    /// 이 맥에서 특징을 뽑는 방식의 번호. 쓸 수 없는 맥이면 nil이다.
    /// 앱을 켤 때 빈 그림으로 한 번 돌려 본다. 말썽이 생기더라도 화면을 덮은 뒤가 아니라 이때 드러나고, 첫 비교도 느려지지 않는다.
    static let version: Int? = {
        var blank: CVPixelBuffer?
        CVPixelBufferCreate(nil, 640, 360, kCVPixelFormatType_32BGRA, nil, &blank)
        let face = VNFaceObservation(boundingBox: CGRect(x: 0.4, y: 0.3, width: 0.2, height: 0.35))
        return blank.flatMap { read(face, with: VNImageRequestHandler(cvPixelBuffer: $0)) }?.print.version
    }()

    static func read(_ face: VNFaceObservation, with handler: VNImageRequestHandler) -> NearFace? {
        guard let request = kind?.init(), request.responds(to: NSSelectorFromString("setInputFaceObservations:")) else { return nil }
        // 이미 찾은 얼굴을 넘겨주면 다시 찾지 않아서 빠르다.
        request.setValue([face], forKey: "inputFaceObservations")
        guard (try? handler.perform([request])) != nil,
              let found = request.results?.first as? VNFaceObservation,
              let print = value("faceprint", of: found) as? NSObject,
              let data = value("descriptorData", of: print) as? Data,
              let version = value("requestRevision", of: print) as? Int,
              let count = value("elementCount", of: print) as? Int, count > 0, data.count == count * MemoryLayout<Float>.size
        else { return nil }
        let numbers = data.withUnsafeBytes { raw in (0..<count).map { raw.loadUnaligned(fromByteOffset: $0 * 4, as: Float.self) } }
        let degrees = { (angle: NSNumber?) in (angle?.doubleValue ?? 0) * 180 / .pi }
        return NearFace(
            print: FacePrint(numbers: numbers, version: version),
            turn: degrees(face.yaw), nod: degrees(face.pitch), width: face.boundingBox.width
        )
    }

    private static func value(_ name: String, of object: NSObject) -> Any? {
        object.responds(to: NSSelectorFromString(name)) ? object.value(forKey: name) : nil
    }
}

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

    func save(to file: URL = file) throws {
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
