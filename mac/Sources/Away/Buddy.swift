import AppKit

/// 자리 비움 화면을 지키는 얼굴 하나. 생김새와 이름은 screen/faces에 있고,
/// 점검용 앱의 --selfcheck buddies가 그것을 읽어 목록(list.json)과 작은 그림을 만든다.
struct Buddy: Codable, Equatable {
    let id: String, title: String

    struct Family: Codable, Equatable {
        let id: String, title: String, paper: String
        let items: [Buddy]
    }

    static let folder = Bundle.main.resourceURL?.appending(path: "screen/characters", directoryHint: .isDirectory)
    static let families: [Family] = {
        guard let folder, let data = try? Data(contentsOf: folder.appending(path: "list.json")) else { return [] }
        return (try? JSONDecoder().decode([Family].self, from: data)) ?? []
    }()

    static func picture(_ id: String) -> NSImage? { folder.flatMap { NSImage(contentsOf: $0.appending(path: "\(id).png")) } }
}

/// 무엇을 띄울지 고른 것
struct BuddyChoice: Equatable {
    /// 매번 다르게 띄울 때, 어디에서 고를지
    enum Mix: String, CaseIterable { case none, family, all }

    static let standard = "dot/dot"

    var id = standard
    var mix = Mix.none

    var family: String { String(id.prefix { $0 != "/" }) }

    /// 이번에 띄울 얼굴. 목록에 없는 것은 화면 쪽에서 첫 번째 얼굴로 바꾼다.
    func pick(from families: [Buddy.Family] = Buddy.families) -> String {
        guard mix != .none else { return id }
        return families.filter { mix == .all || $0.id == family }.flatMap(\.items).randomElement()?.id ?? id
    }
}

@MainActor
extension BuddyChoice {
    @Saved("face") private static var savedID = standard
    @Saved("faceMix") private static var savedMix = Mix.none

    static var current: BuddyChoice {
        get { BuddyChoice(id: savedID, mix: savedMix) }
        set { (savedID, savedMix) = (newValue.id, newValue.mix) }
    }
}
