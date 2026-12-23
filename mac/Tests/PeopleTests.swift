import CoreImage
import XCTest
@testable import CafeMode

/// 사람 사진 대신 그린 얼굴(drawn-face.png)로, 찾기부터 화면 위치 계산까지 한 번에 본다.
final class PeopleTests: XCTestCase {
    func testDrawnFaceOnCameraLeftIsSeenOnScreenRight() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "drawn-face.png")
        let look = PeopleWatcher().look(at: try buffer(XCTUnwrap(CIImage(contentsOf: file))))
        let people = look.people
        XCTAssertEqual(people.count, 1, "얼굴과 상반신을 한 사람으로 센다")
        let person = try XCTUnwrap(people.first)
        XCTAssertEqual(person.x, 0.75, accuracy: 0.03)
        XCTAssertEqual(person.y, 0.44, accuracy: 0.05)
        XCTAssertEqual(person.size, 0.34, accuracy: 0.05)
        XCTAssertTrue(look.faces.isEmpty, "얼굴을 등록하지 않았으면 특징을 뽑지 않는다")
    }

    /// 거리와 밝기가 달라져도 같은 얼굴이면 알아본다. 다른 사람을 가리는 것은 FaceTests에서 본다.
    func testKnowsTheSameDrawnFaceAgain() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "drawn-face.png")
        let drawing = try XCTUnwrap(CIImage(contentsOf: file))
        let watcher = PeopleWatcher()
        watcher.readsFaces = true
        let first = try XCTUnwrap(watcher.look(at: buffer(drawing)).faces.first)
        let owner = OwnerFace(prints: [first.print])
        XCTAssertEqual(first.width, 0.14, accuracy: 0.03)

        let farther = drawing.transformed(by: .init(scaleX: 0.75, y: 0.75)).applyingFilter("CIColorControls", parameters: ["inputBrightness": -0.12])
            .composited(over: CIImage(color: .gray).cropped(to: drawing.extent))
        let again = try XCTUnwrap(watcher.look(at: buffer(farther)).faces.first)
        XCTAssertGreaterThan(try XCTUnwrap(owner.likeness(in: [again])), OwnerFace.same)
    }

    func testEmptyTableHasNobody() throws {
        let table = CIImage(color: CIColor(red: 0.72, green: 0.68, blue: 0.62)).cropped(to: CGRect(x: 0, y: 0, width: 1280, height: 720))
        XCTAssertEqual(PeopleWatcher().look(at: try buffer(table)).people, [])
    }

    private func buffer(_ image: CIImage) throws -> CVPixelBuffer {
        var made: CVPixelBuffer?
        let options = [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary
        // 내장 카메라가 주는 것과 같은 색 형식이다.
        CVPixelBufferCreate(nil, 1280, 720, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange, options, &made)
        let result = try XCTUnwrap(made)
        CIContext().render(image, to: result)
        return result
    }
}
