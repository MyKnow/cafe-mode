import AppKit

/// 자리 비움 화면을 미리 보는 창. 아이콘이 노치에 가려지면 이 창으로 앱을 쓴다.
final class PreviewWindow: NSWindow {
    let screenView: ScreenView
    private let enrollButton: NSButton

    init(message: String, target: AppDelegate) {
        screenView = ScreenView(message: message, preview: true)
        enrollButton = NSButton(title: "", target: target, action: #selector(AppDelegate.enroll))
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 672),
            styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false
        )
        title = "카페 모드"
        isReleasedWhenClosed = false
        contentMinSize = NSSize(width: 640, height: 464)

        let buttons = NSStackView(views: [
            NSButton(title: "설정…", target: target, action: #selector(AppDelegate.showSettings)),
            enrollButton,
            NSView(),
            NSButton(title: "30초만 체험하기", target: target, action: #selector(AppDelegate.startTrial)),
            NSButton(title: "자리 비우기", target: target, action: #selector(AppDelegate.startAway)),
        ])
        buttons.edgeInsets = NSEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        let content = NSStackView(views: [screenView, buttons])
        content.orientation = .vertical
        content.spacing = 0
        for view in [screenView, buttons] { view.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true }
        contentView = content
        showFaceState()
        center()
    }

    /// 얼굴을 등록하거나 지우면 단추의 말이 바뀐다.
    func showFaceState() {
        enrollButton.title = OwnerFace.current == nil ? "얼굴 등록…" : "얼굴 다시 등록…"
        enrollButton.isHidden = !FaceReader.isUsable
    }
}
