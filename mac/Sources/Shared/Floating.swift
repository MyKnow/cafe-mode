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
            let corner = NSPoint(x: (screen.midX - size.width / 2).rounded(), y: screen.maxY - size.height - 10)
            window.setFrame(NSRect(origin: corner, size: size), display: true)
        }
        window.orderFrontRegardless()
        window.invalidateShadow()
    }
}

/// 다른 앱을 쓰던 중에 눌러도 첫 번째 클릭부터 듣는다.
private final class Host<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for _: NSEvent?) -> Bool { true }
}

/// 커피색 동그라미 안의 그림
struct Badge: View {
    let symbol: String, size: CGFloat

    var body: some View {
        Image(systemName: symbol).font(.system(size: size * 0.48, weight: .medium)).foregroundStyle(.white)
            .frame(width: size, height: size).background(Circle().fill(Color.coffee)).accessibilityHidden(true)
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
