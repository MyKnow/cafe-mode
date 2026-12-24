import CoreImage
import XCTest
@testable import CafeMode

/// 사람 사진 대신 그린 얼굴(drawn-face.png)로, 찾기부터 화면 위치 계산까지 한 번에 본다.
final class PeopleTests: XCTestCase {
    func testDrawnFaceOnCameraLeftIsSeenOnScreenRight() throws {
        let look = try PeopleWatcher().look(at: buffer(drawing()))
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
        let drawing = try drawing()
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

    private func drawing() throws -> CIImage {
        try XCTUnwrap(CIImage(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "drawn-face.png")))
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

final class PersonTests: XCTestCase {
    func testCameraLeftIsScreenRightAndUpIsUp() {
        let people = Person.from(faces: [CGRect(x: 0.1, y: 0.7, width: 0.1, height: 0.2)], bodies: [])
        XCTAssertEqual(people.count, 1)
        XCTAssertEqual(people[0].x, 0.85, accuracy: 1e-9)
        XCTAssertEqual(people[0].y, 0.2, accuracy: 1e-9)
        XCTAssertEqual(people[0].size, 0.26, accuracy: 1e-9)
    }

    func testBodyOfAKnownFaceIsNotCountedTwice() {
        let face = CGRect(x: 0.45, y: 0.6, width: 0.1, height: 0.15)
        let same = CGRect(x: 0.35, y: 0.1, width: 0.3, height: 0.65)
        let other = CGRect(x: 0.0, y: 0.1, width: 0.2, height: 0.5)
        let people = Person.from(faces: [face], bodies: [same, other])
        XCTAssertEqual(people.count, 2)
        XCTAssertEqual(people[1].x, 0.9, accuracy: 1e-9)
        XCTAssertEqual(people[1].y, 0.5, accuracy: 1e-9, "머리는 상반신 위쪽에 있다")
        XCTAssertEqual(people[1].size, 0.2, accuracy: 1e-9)
    }
}

final class PaceTests: XCTestCase {
    func testNewNearFaceIsWatchedCloselyButNotForever() {
        var pace = Pace()
        XCTAssertEqual(pace.rest(afterNearFace: false, at: 100), Pace.calm)
        XCTAssertEqual(pace.rest(afterNearFace: true, at: 101), 0)
        XCTAssertEqual(pace.rest(afterNearFace: true, at: 103.9), 0)
        XCTAssertEqual(pace.rest(afterNearFace: true, at: 104.1), Pace.calm, "앞에 계속 앉아 있는 사람 때문에 배터리를 쓰지 않는다")
        XCTAssertEqual(pace.rest(afterNearFace: false, at: 105), Pace.calm)
        XCTAssertEqual(pace.rest(afterNearFace: true, at: 106), 0, "자리를 떴다가 돌아오면 다시 자주 본다")
    }
}
