import AppKit

/// 얼굴 등록 창. 커피잔에 비친 얼굴을 보면서 정면과 네 방향을 한 번씩 보여 주면 끝난다.
@MainActor
final class EnrollWindow: NSWindow, NSWindowDelegate {
    var onSave: (() -> Void)?
    var onTry: (() -> Void)?
    var onClose: (() -> Void)?

    private let watcher = PeopleWatcher()
    private let cup: CupMirror
    private let guide = NSTextField(labelWithString: "카메라를 켜고 있어요")
    private let detail = NSTextField(labelWithString: "사진은 저장하지 않아요. 얼굴 특징만 숫자로 바꿔 이 맥에 둬요.")
    private let leave = NSButton(title: "취소", target: nil, action: nil)
    private let next = NSButton(title: "이대로 마치기", target: nil, action: nil)
    private var progress = Enrollment()
    private var owner: OwnerFace?
    private let file: URL

    init(file: URL = OwnerFace.file) {
        self.file = file
        cup = CupMirror(session: watcher.session)
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 540),
            styleMask: [.titled, .closable], backing: .buffered, defer: false
        )
        title = "얼굴 등록"
        isReleasedWhenClosed = false
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = NSColor(hex: 0x1C130D)
        titlebarAppearsTransparent = true
        delegate = self

        guide.font = .systemFont(ofSize: 19, weight: .bold)
        detail.font = .systemFont(ofSize: 13)
        detail.textColor = .secondaryLabelColor
        for button in [leave, next] {
            button.target = self
            button.controlSize = .large
        }
        leave.action = #selector(NSWindow.performClose(_:))
        next.action = #selector(goNext)
        next.isEnabled = false

        let buttons = NSStackView(views: [leave, next])
        let stack = NSStackView(views: [cup, guide, detail, buttons])
        stack.orientation = .vertical
        stack.spacing = 8
        stack.setCustomSpacing(18, after: cup)
        stack.setCustomSpacing(24, after: detail)
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 20, bottom: 24, right: 20)
        contentView = stack
        setContentSize(NSSize(width: 460, height: stack.fittingSize.height))
        center()
    }

    func begin() async {
        watcher.readsFaces = true
        watcher.onLook = { [weak self] in self?.saw($0) }
        guard await watcher.start() else {
            guide.stringValue = "카메라를 켜지 못했어요"
            return
        }
        cup.showMirror()
    }

    func saw(_ look: Look) {
        // 잠그면 그만둔다. 잠근 동안 카메라를 켜 두지 않고, 그사이 앞에 앉은 사람을 등록하지도 않는다.
        if LockScreen.isShowing { return close() }
        // 등록하는 사람이 가장 가까이 있다. 멀리 있는 얼굴은 비교하지 않으므로 여기 오지 않는다.
        let face = look.faces.first
        if let owner { return showScore(face.map(owner.likeness)) }
        let step = progress.add(face)
        cup.fill(Set(progress.sides.keys))
        next.isEnabled = progress.front != nil
        switch step {
        case .findFace where look.people.isEmpty: guide.stringValue = "커피잔에 얼굴을 비춰 주세요"
        case .findFace, .comeCloser: guide.stringValue = "조금 더 가까이 와 주세요"
        case .lookStraight: guide.stringValue = "화면을 똑바로 봐 주세요"
        case .turnHead: guide.stringValue = "고개를 천천히 돌려 접시 테두리를 채워 주세요"
        case .someoneElse: guide.stringValue = "다른 얼굴이 보여요. 한 사람만 비춰 주세요"
        case .done: save()
        }
    }

    private func save() {
        let owner = OwnerFace(prints: progress.prints)
        do { try owner.save(to: file) } catch {
            // 볼 때마다 다시 저장하려 들지 않게 카메라를 끈다. 단추를 누르면 한 번 더 해 본다.
            watcher.stop()
            guide.stringValue = "저장하지 못했어요"
            detail.stringValue = error.localizedDescription
            return
        }
        self.owner = owner
        cup.fill(Set(Enrollment.Side.allCases))
        guide.stringValue = "등록했어요. 이제 얼굴로 열려요"
        leave.title = "닫기"
        next.title = "30초만 체험하기"
        onSave?()
    }

    /// 안경을 벗거나 마스크를 써 보면서 열릴 만한지 바로 확인할 수 있다.
    private func showScore(_ likeness: Float?) {
        let limit = Int((OwnerFace.same * 100).rounded(.up))
        detail.stringValue = if let likeness {
            "지금 얼굴은 \(Int(likeness * 100))점이에요. \(limit)점부터 열리고 높을수록 빨라요."
        } else {
            "얼굴을 비추면 몇 점인지 보여요. \(limit)점부터 열려요."
        }
    }

    @objc private func goNext() {
        guard owner != nil else { return save() }
        let onTry = onTry
        close()
        onTry?()
    }

    func windowWillClose(_: Notification) {
        watcher.stop()
        onClose?()
    }
}
