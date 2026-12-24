import AppKit
import SwiftUI

/// 화면 위쪽에 뜨는, 누를 수 있는 알림
@MainActor
final class Notice {
    private let floating: Floating<NoticeView>
    var window: NSPanel { floating.window }
    private let action: (() -> Void)?
    private var left: Double
    private var isHovered = false
    private var timer: Timer?

    init(_ title: String, _ detail: String, symbol: String, button: String? = nil, seconds: Double = 15, action: (() -> Void)? = nil) {
        self.action = action
        left = seconds
        let view = NoticeView(title: title, detail: detail, symbol: symbol, button: button)
        floating = Floating(view)
        var wired = view
        wired.onPress = { [weak self] in self?.pressed() }
        wired.onClose = { [weak self] in self?.close() }
        wired.onHover = { [weak self] in self?.isHovered = $0 }
        floating.show(wired)
        NSAccessibility.post(element: window, notification: .announcementRequested, userInfo: [
            .announcement: "\(title). \(detail)", .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
        timer = .every(0.5, for: self) { $0.tick() }
    }

    /// 읽거나 누르려고 마우스를 올려 둔 동안에는 사라지지 않는다.
    private func tick() {
        if !isHovered { left -= 0.5 }
        if left <= 0 { close() }
    }

    func pressed() {
        close()
        action?()
    }

    func close() {
        timer?.invalidate()
        window.orderOut(nil)
    }

    /// 알림을 띄울 때 이어폰을 끼고 있으면 작은 소리를 낸다. 스피커로는 카페에 울리니 내지 않는다.
    /// 손을 올려 두었다면 트랙패드도 톡 친다.
    static func nudge() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        guard Sound.isPrivate, let sound = NSSound(named: "Glass") else { return }
        sound.volume = 0.4
        sound.play()
    }
}

struct NoticeView: View {
    let title: String, detail: String, symbol: String, button: String?
    var onPress: () -> Void = {}
    var onClose: () -> Void = {}
    var onHover: (Bool) -> Void = { _ in }

    var body: some View {
        HStack(spacing: 12) {
            Badge(symbol: symbol, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 12)).foregroundStyle(.secondary).monospacedDigit().fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let button {
                Button(action: onPress) { Text(button).font(.system(size: 12, weight: .semibold)).padding(.horizontal, 12).padding(.vertical, 7) }
                    .buttonStyle(Filled(shape: Capsule())).fixedSize()
            }
            Button(action: onClose) {
                Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).frame(width: 20, height: 20).contentShape(Rectangle())
            }
            .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("닫기")
        }
        .padding(12)
        .frame(width: 430)
        .floatingBack(16)
        .onHover(perform: onHover)
    }
}
