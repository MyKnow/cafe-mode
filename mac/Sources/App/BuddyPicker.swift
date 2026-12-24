import SwiftUI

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
                        .background(Color(css: family.paper), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous).inset(by: -2)
                                .strokeBorder(Color.coffee, lineWidth: isChosen ? 3 : 0)
                        )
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
    init(css: String) {
        var digits = Array(css.dropFirst())
        if digits.count == 3 { digits = digits.flatMap { [$0, $0] } }
        self.init(nsColor: NSColor(hex: Int(String(digits), radix: 16) ?? 0))
    }
}
