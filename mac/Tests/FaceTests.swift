import Vision
import XCTest
@testable import CafeMode

final class LeavingRulesTests: XCTestCase {
    /// 1초에 여덟 번 보는 카메라를 흉내 낸다. 떠났다고 본 시각을 돌려준다.
    private func watch(_ rules: inout LeavingRules, _ from: TimeInterval, _ to: TimeInterval, likeness: Float? = nil, seatTaken: Bool = false) -> TimeInterval? {
        for time in stride(from: from, to: to, by: 0.125) {
            rules.saw(likeness: likeness, seatTaken: seatTaken, at: time)
            if rules.hasLeft(at: time) { return time }
        }
        return nil
    }

    func testStaysOpenWhileTheOwnerSits() {
        var rules = LeavingRules(startedAt: 100)
        XCTAssertNil(watch(&rules, 100.7, 160, likeness: 0.94, seatTaken: true))
        XCTAssertNil(watch(&rules, 160, 190, seatTaken: true), "고개를 숙이고 짐을 챙긴다")
        XCTAssertNil(watch(&rules, 190, 200, likeness: 0.80, seatTaken: true), "어두워서 점수가 낮은 주인")
    }

    func testCoversOneSecondAfterTheOwnerLeaves() throws {
        var rules = LeavingRules(startedAt: 100)
        XCTAssertNil(watch(&rules, 100, 110, likeness: 0.94, seatTaken: true))
        XCTAssertEqual(try XCTUnwrap(watch(&rules, 110, 120)), 111, accuracy: 0.13)
    }

    func testCoversWhenSomebodyElseTakesTheSeat() {
        var rules = LeavingRules(startedAt: 100)
        XCTAssertNil(watch(&rules, 100, 110, likeness: 0.94, seatTaken: true))
        XCTAssertNotNil(watch(&rules, 110, 112, likeness: 0.4, seatTaken: true))
    }

    func testCoversEvenIfTheCameraShowsNothing() {
        let rules = LeavingRules(startedAt: 100)
        XCTAssertFalse(rules.hasLeft(at: 103.9))
        XCTAssertTrue(rules.hasLeft(at: 104))
    }

    func testCoversWhenTheOwnerLeftBeforeTheCameraWasReady() throws {
        var rules = LeavingRules(startedAt: 100)
        XCTAssertEqual(try XCTUnwrap(watch(&rules, 100.75, 110)), 101.75, accuracy: 0.13)
    }
}

final class FaceRulesTests: XCTestCase {
    /// 몇 번 만에 여는지 센다. 안 열리면 nil이다.
    private func looks(_ likeness: [Float?], times: Int = 3000) -> Int? {
        var rules = FaceRules()
        return (1...times).first { rules.saw(likeness: likeness[($0 - 1) % likeness.count]) }
    }

    func testOpensAtFirstSightOfTheOwner() {
        XCTAssertEqual(looks([0.93]), 1)
        XCTAssertEqual(looks([0.88, 0.94]), 2, "막 나타나서 조금 흐릿할 때")
    }

    func testOpensQuicklyEvenWithAMiddlingScore() throws {
        XCTAssertLessThan(try XCTUnwrap(looks([0.86, 0.87, 0.865])), 6, "안경을 쓰거나 어두워서 점수가 조금 낮은 날")
    }

    func testLookAlikeAroundTheLimitDoesNotOpen() {
        // 견본 사진에서 가장 닮은 어린 남매가 움직일 때 나온 점수이다.
        XCTAssertNil(looks([0.845, 0.852, 0.858, 0.861, 0.857, 0.849, 0.844]))
    }

    func testOneWrongGlanceDoesNotOpen() {
        XCTAssertNil(looks([0.885, 0.70, 0.72, 0.71]))
        XCTAssertNil(looks([0.885, nil]))
    }

    func testStrangerNeverOpens() {
        XCTAssertNil(looks([0.80]))
        XCTAssertNil(looks([nil]))
    }
}

final class EnrollmentTests: XCTestCase {
    private func face(turn: Double = 0, nod: Double = 0, width: Double = 0.2, _ numbers: [Float] = [1, 0, 0]) -> NearFace {
        NearFace(print: FacePrint(numbers: numbers, version: 1), turn: turn, nod: nod, width: width)
    }

    func testFrontAndFourSidesCompleteIt() {
        var progress = Enrollment()
        XCTAssertEqual(progress.add(nil), .findFace)
        XCTAssertEqual(progress.add(face(width: 0.1)), .comeCloser)
        XCTAssertEqual(progress.add(face(turn: 25)), .lookStraight)
        // 화면이 뒤로 젖혀져 있으면 정면을 봐도 고개를 숙인 것처럼 보인다. 그래서 정면과의 차이로 센다.
        for expected in [Enrollment.Step.lookStraight, .lookStraight, .turnHead] {
            XCTAssertEqual(progress.add(face(nod: 12)), expected)
        }
        XCTAssertEqual(progress.add(face(turn: 20, nod: 12)), .turnHead)
        XCTAssertEqual(Set(progress.sides.keys), [.left])
        XCTAssertEqual(progress.add(face(turn: -20, nod: 12)), .turnHead)
        XCTAssertEqual(progress.add(face(nod: 22)), .turnHead)
        XCTAssertEqual(progress.add(face(nod: 2)), .done)
        XCTAssertEqual(progress.prints.count, 5)
    }

    func testAnotherPersonIsNotAdded() {
        var progress = Enrollment()
        for _ in 0..<3 { _ = progress.add(face()) }
        XCTAssertEqual(progress.add(face(turn: 20, [0.5, 0.87, 0])), .someoneElse)
        XCTAssertTrue(progress.sides.isEmpty)
    }

    func testFrontWaitsUntilTheFaceIsSteady() {
        var progress = Enrollment()
        _ = progress.add(face([1, 0, 0]))
        _ = progress.add(face([1, 0, 0]))
        XCTAssertEqual(progress.add(face([0.7, 0.7, 0])), .lookStraight)
        XCTAssertNil(progress.front)
    }
}

final class OwnerFaceTests: XCTestCase {
    func testSavedFileIsPrivateAndCanBeErased() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "cafe-mode-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "face/owner.json")
        let owner = OwnerFace(prints: [FacePrint(numbers: [0.6, 0.8], version: 7)])
        XCTAssertNil(OwnerFace.load(from: file))
        try owner.save(to: file)
        try owner.save(to: file)
        XCTAssertEqual(OwnerFace.load(from: file), owner)
        let access = try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
        XCTAssertEqual(access, 0o600, "이 맥의 다른 사용자가 읽을 수 없다")
        XCTAssertEqual(try file.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
        try OwnerFace.erase(file)
        XCTAssertNil(OwnerFace.load(from: file))
    }

    func testThisMacCanCompareFaces() {
        XCTAssertNotNil(FaceReader.version, "nil이면 이 macOS에서는 얼굴로 여는 기능이 빠진다")
    }

    func testPrintsFromAnotherVersionNeverMatch() {
        let old = OwnerFace(prints: [FacePrint(numbers: [1, 0], version: 1)])
        XCTAssertEqual(old.likeness(to: NearFace(print: FacePrint(numbers: [1, 0], version: 2), turn: 0, nod: 0, width: 0.2)), 0)
    }

    /// macOS에 딸려 온 사진 앱 견본에서, 한 사람을 등록하면 그 사람의 다른 사진만 알아보는지 본다.
    /// 견본이 없는 맥에서는 건너뛴다. macOS가 바뀐 뒤 기준값이 여전히 맞는지도 이 시험으로 안다.
    func testKnowsOnlyTheSamePersonInSamplePhotos() throws {
        let folder = "/System/Library/Templates/Data/Library/Application Support/Apple/Photos/Print Products/Previews"
        // 한 줄에 한 사람이다. 그 사람 얼굴이 가장 크게 나온 사진만 골랐다.
        let people = [
            ["HolidayColors-FoldedCard/HolidayColors-FoldedCard_28F9B632-8803-4DCB-9F18-DD746D4E6045", "HolidayColors-Postcard/HolidayColors-Postcard-V_9B3CDF3D-4623-48A6-84DE-0D3C487C6CEC"],
            ["PictureCard-FoldedCard/PictureCard-FoldedCard-V_98EBEBDD-7481-44AC-BC15-92CEE4D0B26C", "PictureCard-FoldedCard/PictureCard-FoldedCard-V_C8B70EC8-A0D7-4B45-8B2F-8C0FE86A3DF2"],
            ["BentoBox/BentoBox-SQ_7119B111-E6DB-45AD-8CC3-A712ABB6B6AE", "HolidayColors-FoldedCard/HolidayColors-FoldedCard-V_8C9DF250-E520-4E1B-B0DD-F0DB1F77C980"],
            ["HolidayColors-FoldedCard/HolidayColors-FoldedCard-V_33163308-08B0-45A8-B1A1-E6AA996CD2DE", "HolidayColors-FoldedCard/HolidayColors-FoldedCard_458B9CFE-B06D-477B-8CB4-FAE53FC63B72"],
        ]
        let photos = people.map { $0.map { name -> URL in
            let parts = name.split(separator: "/")
            return URL(fileURLWithPath: "\(folder)/\(parts[0])_Preview.pppreview/Contents/Resources/\(parts[1]).png")
        } }
        try XCTSkipUnless(photos.joined().allSatisfy { FileManager.default.fileExists(atPath: $0.path) }, "견본 사진이 없는 macOS이다")
        let faces = try photos.map { try $0.map(largestFace) }
        for (index, own) in faces.enumerated() {
            let owner = OwnerFace(prints: [own[0].print])
            XCTAssertGreaterThanOrEqual(owner.likeness(to: own[1]), OwnerFace.same, "\(index)번 사람의 다른 사진")
            for other in faces.indices where other != index {
                for face in faces[other] { XCTAssertLessThan(owner.likeness(to: face), OwnerFace.same, "\(index)번과 \(other)번") }
            }
        }
    }

    private func largestFace(_ photo: URL) throws -> NearFace {
        let handler = VNImageRequestHandler(url: photo)
        let find = VNDetectFaceRectanglesRequest()
        try handler.perform([find])
        let largest = try XCTUnwrap(find.results?.max { $0.boundingBox.width < $1.boundingBox.width })
        return try XCTUnwrap(FaceReader.read(largest, with: handler))
    }
}
