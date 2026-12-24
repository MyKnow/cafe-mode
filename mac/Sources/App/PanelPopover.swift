import AppKit
import SwiftUI

/// 커피잔 아이콘 밑에 열리는 패널. 닫히면 쓰던 앱에서 바로 이어 칠 수 있게 한다.
@MainActor
final class PanelPopover: NSObject, NSPopoverDelegate {
    private let popover = NSPopover()
    private let model: Model<PanelState>
    private let isAway: () -> Bool
    private var reading: Timer?
    private var closedAt: TimeInterval = 0
    private var lastApp: NSRunningApplication?

    var isShown: Bool { popover.isShown }
    var window: NSWindow? { popover.contentViewController?.view.window }

    init(model: Model<PanelState>, isAway: @escaping () -> Bool) {
        self.model = model
        self.isAway = isAway
        super.init()
        let content = NSHostingController(rootView: Panel(model: model))
        content.sizingOptions = .preferredContentSize
        popover.contentViewController = content
        popover.behavior = .transient
        popover.delegate = self
    }

    func toggle(under icon: NSView) {
        if isShown { return popover.performClose(nil) }
        // 열린 패널은 아이콘을 누르는 순간 먼저 닫힌다. 그 누름으로 다시 열리지 않게 한다.
        guard .uptime - closedAt > 0.2 else { return }
        // 상태는 열려 있는 동안에만 새로 읽는다.
        model.refresh()
        reading?.invalidate()
        reading = .every(2, for: model) { $0.refresh() }
        lastApp = NSApp.isActive ? nil : NSWorkspace.shared.frontmostApplication
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: icon.bounds, of: icon, preferredEdge: .minY)
        window?.makeKey()
    }

    func close() { popover.close() }

    func popoverDidClose(_: Notification) {
        closedAt = .uptime
        reading?.invalidate()
        Task {
            try? await Task.sleep(for: .seconds(0.1))
            giveBackFocus()
        }
    }

    /// 우리 창을 열었거나 화면을 덮고 있으면 그대로 둔다.
    private func giveBackFocus() {
        defer { lastApp = nil }
        guard let lastApp, NSApp.isActive, !isShown, NSApp.modalWindow == nil, !isAway(),
              !NSApp.windows.contains(where: { $0.isVisible && $0.styleMask.contains(.titled) }) else { return }
        lastApp.comeBack()
    }
}
