import JavaScriptCore
import XCTest
@testable import CafeMode

final class BuddyTests: XCTestCase {
    private let screen = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "../../screen").standardizedFileURL

    func testPick() {
        let families = ["a", "b"].map { f in Buddy.Family(id: f, title: f, paper: "#000", items: (1...3).map { Buddy(id: "\(f)/\($0)", title: "") }) }
        XCTAssertEqual(BuddyChoice(id: "b/2").pick(from: families), "b/2")
        XCTAssertEqual(BuddyChoice(id: "b/2").family, "b")
        XCTAssertEqual(BuddyChoice(id: "b/2", mix: .all).pick(from: []), "b/2")
        for _ in 0..<50 { XCTAssertTrue(BuddyChoice(id: "b/2", mix: .family).pick(from: families).hasPrefix("b/")) }
        XCTAssertEqual(Set((0..<300).map { _ in BuddyChoice(id: "b/2", mix: .all).pick(from: families) }).count, 6)
    }

    /// 캐릭터를 더하거나 빼거나 이름을 바꾼 뒤 목록과 그림을 다시 만들었는지 본다. 만드는 법은 docs/details.md의 폴더에 있다.
    /// 그림은 파일이 있는지만 보므로, 모양이나 색만 고친 것은 알아채지 못한다.
    func testListAndPicturesMatchTheFaces() throws {
        let folder = screen.appending(path: "characters")
        let listed = try JSONDecoder().decode([Buddy.Family].self, from: Data(contentsOf: folder.appending(path: "list.json")))
        XCTAssertEqual(listed, try drawn(), "list.json이 faces 폴더와 다르다")
        let ids = listed.flatMap(\.items).map(\.id)
        let pictures = try FileManager.default.subpathsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".png") }
        XCTAssertEqual(Set(pictures).symmetricDifference(ids.map { "\($0).png" }), [], "그림이 없거나 남는다")
        XCTAssertTrue(ids.contains(BuddyChoice.standard))
        let designs = { try self.scripts(in: $0).filter { $0.hasPrefix("faces/") } }
        XCTAssertEqual(try designs("gallery.html"), try designs("index.html"), "모아 보기에 빠진 디자인이 있다")
        let files = try FileManager.default.contentsOfDirectory(atPath: screen.appending(path: "faces").path).filter { $0.hasSuffix(".js") }
        XCTAssertEqual(try designs("index.html").sorted(), files.map { "faces/\($0)" }.sorted(), "index.html에 적지 않은 디자인이 있다")
    }

    /// 화면에서는 표정이 서서히 섞여 적힌 숫자에 딱 닿지 않는다. 그 작은 차이로 그림이 달라지면 표정이 돌아와도 얼굴은 돌아오지 않는다.
    func testTinyDifferencesDoNotChangeTheFaces() throws {
        XCTAssertEqual(try faces(where: """
            const same = (a, b) => a.length === b.length && a.every((value, i) => value === b[i] || Math.abs(value - b[i]) < 1e-6);
            const moved = (by) => draw(Object.fromEntries(Object.entries(mood).map(([name, value]) => [name, value + by])));
            return ![1e-9, -1e-9].every((by) => same(draw(mood), moved(by)));
            """), [])
    }

    /// WebKit은 거의 곧은 굽은 선의 양 끝을 가시처럼 길게 그린다. 입이 곧게 펴질 때 그런 선을 쓰지 않는지 본다.
    func testAlmostStraightMouthsAreNotCurves() throws {
        XCTAssertEqual(try faces(where: """
            // 시작점과 조절점 둘과 끝점의 높이가 거의 같은 선
            return [1e-3, -1e-3].some((smile) => draw({ ...mood, smile }).some((call, i, calls) =>
                call === 'bezierCurveTo' && [-1, 2, 4].every((n) => Math.abs(calls[i + n] - calls[i + 6]) < 0.01)));
            """), [])
    }

    /// 얼굴마다 여섯 표정으로 check를 돌려서 참이 나온 것. draw는 그리는 대신 무엇을 그리라고 했는지를 차례로 돌려준다.
    private func faces(where check: String) throws -> [String] {
        try XCTUnwrap(page().evaluateScript("""
            let calls;
            const pen = new Proxy({}, {
                get: (_, name) => (...values) => { calls.push(name, ...values.flat()); },
                set: (_, name, value) => calls.push(name, value),
            });
            const face = new Face({ style: {}, getContext: () => pen }), look = { x: 0.3, y: 0.1 };
            face.resize(100, 1);
            const draw = (mood) => { calls = []; face.drawn = null; face.draw(mood, 1, [look, look]); return calls; };
            const check = (mood) => { \(check) };
            Face.families.flatMap((family) => family.items).flatMap(({ id }) => {
                face.wear(id);
                return Object.entries(Face.moods).filter(([, mood]) => check(mood)).map(([name]) => `${id} ${name}`);
            })
            """)?.toArray() as? [String])
    }

    /// 화면 쪽 코드를 그대로 돌려서 얻은 목록
    private func drawn() throws -> [Buddy.Family] {
        let list = try XCTUnwrap(page().evaluateScript("JSON.stringify(Face.families)")?.toString())
        return try JSONDecoder().decode([Buddy.Family].self, from: Data(list.utf8))
    }

    /// 화면 쪽 코드를 읽어 들인 곳
    private func page() throws -> JSContext {
        let page = try XCTUnwrap(JSContext())
        page.exceptionHandler = { XCTFail("화면 쪽 코드가 멈췄다: \($1?.toString() ?? "")") }
        page.evaluateScript("var window = this")
        // screen.js는 진짜 화면이 있어야 돌아서 뺀다.
        for name in try scripts(in: "index.html") where name != "screen.js" {
            page.evaluateScript(try String(contentsOf: screen.appending(path: name), encoding: .utf8))
        }
        return page
    }

    /// 페이지가 부르는 파일들. faces 폴더의 것은 적힌 차례가 곧 디자인의 차례이다.
    private func scripts(in page: String) throws -> [String] {
        try String(contentsOf: screen.appending(path: page), encoding: .utf8).matches(of: #/src="(.+?)"/#).map { String($0.1) }
    }
}
