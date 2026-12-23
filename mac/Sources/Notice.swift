import AppKit
import SwiftUI

/// 화면 위쪽에 뜨는 판. 쓰던 앱에서 초점을 뺏지 않는다.
@MainActor
final class Floating<Content: View> {
    let window = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private let host: Host<Content>

    init(_ content: Content) {
        host = Host(rootView: content)
        window.level = .statusBar
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.contentView = host
    }

    func show(_ content: Content? = nil) {
        if let content { host.rootView = content }
        let size = host.fittingSize
        if let screen = NSScreen.main?.visibleFrame {
            window.setFrame(NSRect(x: (screen.midX - size.width / 2).rounded(), y: screen.maxY - size.height - 10, width: size.width, height: size.height), display: true)
        }
        window.orderFrontRegardless()
        window.invalidateShadow()
    }
}

/// 다른 앱을 쓰던 중에 눌러도 첫 번째 클릭부터 듣는다.
private final class Host<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
}

/// 누를 수 있는 알림
@MainActor
final class Notice {
    private let floating: Floating<NoticeView>
    var window: NSPanel { floating.window }
    private let action: (() -> Void)?
    private var left: Double
    private var isHovered = false
    private var timer: Timer?

    init(_ title: String, _ detail: String, symbol: String, button: String?, seconds: Double = 15, action: (() -> Void)?) {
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
        // 읽거나 누르려고 마우스를 올려 둔 동안에는 사라지지 않는다.
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { return timer.invalidate() }
                if !self.isHovered { self.left -= 0.5 }
                if self.left <= 0 { self.close() }
            }
        }
    }

    func pressed() {
        close()
        action?()
    }

    func close() {
        timer?.invalidate()
        window.orderOut(nil)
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
            if let button { Button(button, action: onPress).buttonStyle(Pill()).fixedSize() }
            Button(action: onClose) { Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).frame(width: 20, height: 20).contentShape(Rectangle()) }
                .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("닫기")
        }
        .padding(12)
        .frame(width: 430)
        .floatingBack(16)
        .onHover(perform: onHover)
    }

    /// 쓰던 앱이 따로 있어도 회색으로 바래지 않는 단추
    private struct Pill: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Capsule().fill(Panel.coffee))
                .brightness(configuration.isPressed ? -0.08 : 0)
        }
    }
}

/// 커피색 동그라미 안의 그림
struct Badge: View {
    let symbol: String, size: CGFloat

    var body: some View {
        Image(systemName: symbol).font(.system(size: size * 0.48, weight: .medium)).foregroundStyle(.white)
            .frame(width: size, height: size).background(Circle().fill(Panel.coffee)).accessibilityHidden(true)
    }
}

extension View {
    /// 떠 있는 판의 바탕. 뒤가 살짝 비친다.
    func floatingBack(_ radius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(Blur()).clipShape(shape).overlay(shape.strokeBorder(.primary.opacity(0.12)))
    }
}

private struct Blur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.state = .active
        return view
    }

    func updateNSView(_: NSVisualEffectView, context: Context) {}
}
