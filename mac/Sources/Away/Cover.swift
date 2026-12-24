import AppKit

/// 모든 모니터를 덮고, 그 위에서 일어나는 입력을 대신 받는다.
@MainActor
final class Cover {
    /// 덮을 자리. 점검할 때만 구석의 작은 자리로 바꾼다.
    static var places = { NSScreen.screens.map(\.frame) }

    var onTouch: (() -> Void)?
    var onPassword: (() -> Void)?
    var onEscape: (() -> Void)?

    private(set) var windows: [CoverWindow] = []
    private var monitor: Any?
    private var travelled = 0.0
    private var movedAt = 0.0

    func show(message: String, fingerprint: NSView?, note: String?) {
        // 지문 그림은 한 군데에만 넣을 수 있어서 메뉴 막대가 있는 모니터에 둔다.
        windows = Self.places().enumerated().map { index, place in
            let window = CoverWindow(
                frame: place, message: message, fingerprint: index == 0 ? fingerprint : nil, note: note
            )
            window.level = .shielding
            window.onPassword = { [weak self] in self?.onPassword?() }
            window.setFrame(place, display: true)
            window.orderFrontRegardless()
            return window
        }
        takeFocus()
        NSCursor.setHiddenUntilMouseMoves(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: [
            .keyDown, .keyUp, .flagsChanged, .mouseMoved, .scrollWheel, .magnify, .swipe, .rotate,
            .leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp, .otherMouseDown,
        ]) { [weak self] event in
            let passes = MainActor.assumeIsolated { self?.passes(event) ?? true }
            return passes ? event : nil
        }
    }

    /// 암호 창이나 스포트라이트가 키보드를 가져가면 도로 가져온다.
    func takeFocus() {
        guard !(NSApp.isActive && NSApp.keyWindow is CoverWindow) else { return }
        NSApp.activate(ignoringOtherApps: true)
        windows.first?.makeKeyAndOrderFront(nil)
    }

    func setLevel(_ level: NSWindow.Level) {
        windows.forEach { $0.level = level }
    }

    func tell(_ function: String, _ value: Any? = nil) {
        windows.forEach { $0.screenView.tell(function, value) }
    }

    func emphasizeUnlock() {
        windows.forEach { $0.emphasizeUnlock() }
    }

    func offerFace(note: String?) {
        windows.forEach { $0.offerFace(note: note) }
    }

    func removeFingerprint() {
        windows.forEach { $0.removeFingerprint() }
    }

    func hide() async {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        // 다 걷히기 전에도 바로 쓸 수 있게 한다.
        windows.forEach { $0.ignoresMouseEvents = true }
        await NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            windows.forEach { $0.animator().alphaValue = 0 }
        }
        windows.forEach { $0.close() }
        windows = []
    }

    /// 여는 단추를 누른 것만 통과시키고 나머지 입력은 모두 삼킨다.
    private func passes(_ event: NSEvent) -> Bool {
        switch event.type {
        case .leftMouseDown, .leftMouseUp:
            if let window = event.window as? CoverWindow, window.isUnlockButton(at: event.locationInWindow) { return true }
            onTouch?()
        case .keyDown where event.keyCode == 53 && onEscape != nil:
            onEscape?()
        case .mouseMoved, .leftMouseDragged:
            // 테이블이 흔들려 커서가 조금 움직인 정도는 넘어간다.
            if event.timestamp - movedAt > 1 { travelled = 0 }
            movedAt = event.timestamp
            travelled += hypot(event.deltaX, event.deltaY)
            if travelled > 60 { onTouch?() }
        case .keyUp, .flagsChanged, .rightMouseUp:
            break
        default:
            onTouch?()
        }
        return false
    }
}

extension NSWindow.Level {
    /// 독과 메뉴 막대, 다른 앱의 창을 모두 가리는 높이
    static let shielding = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
}
