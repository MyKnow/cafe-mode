import AppKit
import WebKit

/// 맥과 윈도우가 같이 쓰는 자리 비움 화면(screen 폴더)을 보여 준다.
final class ScreenView: WKWebView, WKNavigationDelegate {
    private var ready = false
    private var waiting: [() -> Void] = []

    init(message: String, preview: Bool = false) {
        super.init(frame: .zero, configuration: WKWebViewConfiguration())
        navigationDelegate = self
        setValue(false, forKey: "drawsBackground")
        tell("setMessage", message)
        tell("setCharacter", BuddyChoice.current.pick())
        guard let folder = Bundle.main.resourceURL?.appending(path: "screen", directoryHint: .isDirectory) else { return }
        var page = folder.appending(path: "index.html")
        if preview { page.append(queryItems: [URLQueryItem(name: "preview", value: "1")]) }
        loadFileURL(page, allowingReadAccessTo: folder)
    }

    required init?(coder: NSCoder) { nil }

    /// screen.js의 window.cafe에 있는 함수를 부른다. 아직 불러오는 중이면 끝난 뒤에 차례로 부른다.
    func tell(_ function: String, _ value: Any? = nil) {
        let send = { [weak self] in
            self?.callAsyncJavaScript(
                "cafe.\(function)(\(value == nil ? "" : "value"))",
                arguments: value.map { ["value": $0] } ?? [:], in: nil, in: .page
            )
            return
        }
        if ready { send() } else { waiting.append(send) }
    }

    func webView(_: WKWebView, didFinish _: WKNavigation!) {
        ready = true
        waiting.forEach { $0() }
        waiting = []
    }

    func webViewWebContentProcessDidTerminate(_: WKWebView) {
        ready = false
        reload()
    }
}

/// 모니터 한 대를 통째로 덮는 창
final class CoverWindow: NSWindow {
    let screenView: ScreenView
    private let unlockBar = NSStackView()
    private let hint = NSTextField(labelWithString: "")
    private var fingerprint: NSView?
    private var opensByFace = false
    private var note: String?
    var onPassword: (() -> Void)?

    /// note를 주면 여는 단추 대신 그 글만 보여 준다.
    init(frame: NSRect, message: String, fingerprint: NSView?, note: String? = nil) {
        screenView = ScreenView(message: message)
        self.fingerprint = fingerprint
        self.note = note
        super.init(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = true
        backgroundColor = NSColor(red: 0x12 / 255, green: 0x0C / 255, blue: 0x09 / 255, alpha: 1)
        appearance = NSAppearance(named: .darkAqua)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let content = NSView()
        contentView = content
        fillUnlockBar()
        for view in [screenView, unlockBar] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            screenView.topAnchor.constraint(equalTo: content.topAnchor),
            screenView.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            screenView.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            screenView.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            unlockBar.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            unlockBar.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -36),
        ])
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    private func fillUnlockBar() {
        let bar = unlockBar
        bar.spacing = 12
        bar.alphaValue = 0.6
        if let fingerprint { bar.addArrangedSubview(fingerprint) }
        hint.font = .systemFont(ofSize: 15, weight: .medium)
        bar.addArrangedSubview(hint)
        bar.setCustomSpacing(20, after: hint)
        updateHint()
        guard note == nil else { return }
        let button = NSButton(title: "암호로 열기", target: self, action: #selector(askPassword))
        button.controlSize = .large
        button.refusesFirstResponder = true
        bar.addArrangedSubview(button)
    }

    private func updateHint() {
        let ways = switch (opensByFace, fingerprint != nil) {
        case (true, true): "얼굴을 비추거나 지문을 대면 열려요"
        case (true, false): "얼굴을 비추면 열려요"
        case (false, true): "지문을 대면 열려요"
        case (false, false): ""
        }
        hint.stringValue = note ?? ways
        hint.isHidden = hint.stringValue.isEmpty
    }

    @objc private func askPassword() { onPassword?() }

    /// 카메라가 켜지고 등록한 얼굴이 있을 때, 얼굴로도 열 수 있다고 알려 준다.
    func offerFace(note: String?) {
        opensByFace = true
        if let note { self.note = note }
        updateHint()
    }

    /// 누가 만지면 여는 방법을 또렷하게 보여 준다.
    func emphasizeUnlock() {
        unlockBar.animator().alphaValue = 1
    }

    /// 여러 번 틀려서 지문이 막히면 지문 그림과 안내를 뺀다.
    func removeFingerprint() {
        fingerprint?.isHidden = true
        fingerprint = nil
        updateHint()
    }

    func isUnlockButton(at point: NSPoint) -> Bool {
        contentView?.hitTest(point) is NSButton
    }
}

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
            window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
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
