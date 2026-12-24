import AppKit
import SwiftUI

/// 자리 비움 화면을 지키는 얼굴의 목록. 생김새와 이름은 screen/faces에 있고,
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

    static var current: BuddyChoice {
        get {
            let saved = UserDefaults.standard
            return BuddyChoice(id: saved.string(forKey: "face") ?? standard, mix: saved.string(forKey: "faceMix").flatMap(Mix.init) ?? .none)
        }
        set {
            UserDefaults.standard.set(newValue.id, forKey: "face")
            UserDefaults.standard.set(newValue.mix.rawValue, forKey: "faceMix")
        }
    }
}

/// 설정에서 디자인을 고르고, 그 안의 얼굴을 고른다. 디자인만 바꿔 보는 동안에는 고른 얼굴이 그대로다.
struct BuddyPicker: View {
    let choice: BuddyChoice
    let onChange: (BuddyChoice) -> Void
    @State private var shown: String

    init(choice: BuddyChoice, onChange: @escaping (BuddyChoice) -> Void) {
        self.choice = choice
        self.onChange = onChange
        _shown = State(initialValue: choice.family)
    }

    var body: some View {
        Picker("디자인", selection: $shown) {
            ForEach(Buddy.families, id: \.id) { Text($0.title).tag($0.id) }
        }
        if let family = Buddy.families.first(where: { $0.id == shown }) { grid(family) }
        Picker("매번 다르게", selection: Binding { choice.mix } set: { onChange(BuddyChoice(id: choice.id, mix: $0)) }) {
            Text("끔").tag(BuddyChoice.Mix.none)
            Text("고른 디자인 안에서").tag(BuddyChoice.Mix.family)
            Text("전체에서").tag(BuddyChoice.Mix.all)
        }
    }

    private func grid(_ family: Buddy.Family) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 10) {
            ForEach(family.items, id: \.id) { buddy in
                let isChosen = buddy.id == choice.id
                Button { onChange(BuddyChoice(id: buddy.id, mix: choice.mix)) } label: {
                    VStack(spacing: 5) {
                        Group {
                            if let picture = Buddy.picture(buddy.id) { Image(nsImage: picture).resizable().scaledToFit() } else { Color.clear }
                        }
                        .padding(4).frame(height: 60).frame(maxWidth: .infinity)
                        .background(Color(hex: family.paper), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).inset(by: -2).strokeBorder(Panel.coffee, lineWidth: isChosen ? 3 : 0))
                        Text(buddy.title).font(.caption).fontWeight(isChosen ? .semibold : .regular)
                            .foregroundStyle(isChosen ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(buddy.title)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

private extension Color {
    /// #rrggbb 또는 #rgb
    init(hex: String) {
        var digits = Array(hex.dropFirst())
        if digits.count == 3 { digits = digits.flatMap { [$0, $0] } }
        let value = Int(String(digits), radix: 16) ?? 0
        self.init(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }
}
