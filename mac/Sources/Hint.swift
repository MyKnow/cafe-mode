import AppKit
import SwiftUI

/// 화면 위쪽에 잠깐 뜨는 작은 안내. 누르거나 쓰는 것을 방해하지 않는다.
@MainActor
final class Hint {
    private let floating: Floating<HintView>
    var window: NSPanel { floating.window }

    init(_ text: String) {
        floating = Floating(HintView(text: text))
        window.ignoresMouseEvents = true
        floating.show()
    }

    /// 마지막 말을 남기고 사라진다. 말이 없으면 바로 사라진다.
    func close(saying text: String? = nil) {
        guard let text else { return window.orderOut(nil) }
        floating.show(HintView(text: text))
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            window.orderOut(nil)
        }
    }
}

struct HintView: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Badge(symbol: "eyes", size: 26)
            Text(text).font(.system(size: 13, weight: .medium)).lineLimit(1).fixedSize()
        }
        .padding(.leading, 9).padding(.trailing, 18).padding(.vertical, 8)
        .floatingBack(21)
    }
}
