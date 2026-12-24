import AppKit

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
        backgroundColor = .night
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
