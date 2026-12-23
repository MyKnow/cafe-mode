import AppKit
import AVFoundation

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
        super.init(contentRect: NSRect(x: 0, y: 0, width: 460, height: 540), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "얼굴 등록"
        isReleasedWhenClosed = false
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = NSColor(red: 0x1C / 255, green: 0x13 / 255, blue: 0x0D / 255, alpha: 1)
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
        watcher.onLook = { [weak self] look in
            MainActor.assumeIsolated { self?.saw(look) }
        }
        guard await watcher.start() else {
            guide.stringValue = "카메라를 켜지 못했어요"
            return
        }
        cup.showMirror()
    }

    func saw(_ look: Look) {
        // 등록하는 사람이 가장 가까이 있다. 멀리 있는 얼굴은 비교하지 않으므로 여기 오지 않는다.
        let face = look.faces.first
        if let owner { return showScore(face.map(owner.likeness)) }
        let step = progress.add(face)
        cup.fill(Set(progress.sides.keys))
        next.isEnabled = progress.front != nil
        switch step {
        case .findFace: guide.stringValue = look.people.isEmpty ? "커피잔에 얼굴을 비춰 주세요" : "조금 더 가까이 와 주세요"
        case .comeCloser: guide.stringValue = "조금 더 가까이 와 주세요"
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
        detail.stringValue = likeness.map { "지금 얼굴은 \(Int($0 * 100))점이에요. \(limit)점부터 열리고 높을수록 빨라요." } ?? "얼굴을 비추면 몇 점인지 보여요. \(limit)점부터 열려요."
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

/// 위에서 내려다본 커피잔. 커피 자리에 카메라 영상을 거울처럼 비추고, 담은 방향만큼 접시 테두리를 칠한다.
final class CupMirror: NSView {
    private static let size = 340.0
    private let mirror: AVCaptureVideoPreviewLayer
    private var rims: [Enrollment.Side: CAShapeLayer] = [:]

    init(session: AVCaptureSession) {
        mirror = AVCaptureVideoPreviewLayer(session: session)
        super.init(frame: .zero)
        wantsLayer = true
        widthAnchor.constraint(equalToConstant: Self.size).isActive = true
        heightAnchor.constraint(equalToConstant: Self.size).isActive = true
        setAccessibilityLabel("커피잔에 비친 내 얼굴")

        let middle = CGPoint(x: Self.size / 2, y: Self.size / 2)
        add(circle(middle, 166), fill: 0xF3ECE0, shadow: 10)
        for (side, angle) in [(Enrollment.Side.right, 0.0), (.up, 90.0), (.left, 180.0), (.down, 270.0)] {
            let arc = CGMutablePath()
            arc.addArc(center: middle, radius: 150, startAngle: (angle - 40) * .pi / 180, endAngle: (angle + 40) * .pi / 180, clockwise: false)
            add(arc, stroke: 0xDCD0BC, width: 8)
            let rim = add(arc, stroke: 0x2F4F9E, width: 8)
            rim.strokeEnd = 0
            rims[side] = rim
        }
        let handle = CGPoint(x: middle.x + 134 * cos(-0.785), y: middle.y + 134 * sin(-0.785))
        add(circle(handle, 24), stroke: 0xEEE6D9, width: 14, shadow: 4)
        add(circle(middle, 124), fill: 0xFFFDF8, shadow: 8)
        add(circle(middle, 110), fill: 0x432110)

        mirror.frame = CGRect(x: middle.x - 110, y: middle.y - 110, width: 220, height: 220)
        mirror.cornerRadius = 110
        mirror.masksToBounds = true
        mirror.videoGravity = .resizeAspectFill
        layer?.addSublayer(mirror)
    }

    required init?(coder: NSCoder) { nil }

    /// 카메라가 켜진 다음에 불러야 좌우를 뒤집을 수 있다.
    func showMirror() {
        guard let connection = mirror.connection, connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = true
    }

    func fill(_ sides: Set<Enrollment.Side>) {
        for side in sides { rims[side]?.strokeEnd = 1 }
    }

    private func circle(_ center: CGPoint, _ radius: Double) -> CGPath {
        CGPath(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2), transform: nil)
    }

    @discardableResult
    private func add(_ path: CGPath, fill: Int? = nil, stroke: Int? = nil, width: Double = 0, shadow: Double = 0) -> CAShapeLayer {
        let color = { (hex: Int?) in
            hex.map { CGColor(srgbRed: Double($0 >> 16) / 255, green: Double($0 >> 8 & 255) / 255, blue: Double($0 & 255) / 255, alpha: 1) }
        }
        let shape = CAShapeLayer()
        shape.path = path
        shape.fillColor = color(fill)
        shape.strokeColor = color(stroke)
        shape.lineWidth = width
        shape.lineCap = .round
        shape.shadowOpacity = shadow > 0 ? 0.35 : 0
        shape.shadowRadius = shadow
        shape.shadowOffset = CGSize(width: 0, height: -shadow / 3)
        layer?.addSublayer(shape)
        return shape
    }
}
