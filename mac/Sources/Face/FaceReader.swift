import Foundation
import Vision

/// 맥에 들어 있는 얼굴 비교 기능을 부른다. 사진 앱이 사람을 구분할 때 쓰는 것이다.
/// 애플이 공개한 기능이 아니라서, macOS가 바뀌어 쓸 수 없게 되면 얼굴로 여는 기능만 빠진다.
enum FaceReader {
    private static let kind = NSClassFromString("VNCreateFaceprintRequest") as? VNImageBasedRequest.Type

    static var isUsable: Bool { version != nil }

    /// 이 맥에서 특징을 뽑는 방식의 번호. 빈 그림으로 한 번 돌려 봐서 알아낸다. 쓸 수 없는 맥이면 nil이다.
    static let version: Int? = {
        var blank: CVPixelBuffer?
        CVPixelBufferCreate(nil, 640, 360, kCVPixelFormatType_32BGRA, nil, &blank)
        let face = VNFaceObservation(boundingBox: CGRect(x: 0.4, y: 0.3, width: 0.2, height: 0.35))
        return blank.flatMap { read(face, with: VNImageRequestHandler(cvPixelBuffer: $0)) }?.print.version
    }()

    /// 앱을 켤 때 부른다. 말썽이 생기더라도 화면을 덮은 뒤가 아니라 이때 드러나고, 첫 비교도 느려지지 않는다.
    static func warmUp() { _ = version }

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
