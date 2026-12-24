import AppKit
import AVFoundation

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
        let shape = CAShapeLayer()
        shape.path = path
        shape.fillColor = fill.map { NSColor(hex: $0).cgColor }
        shape.strokeColor = stroke.map { NSColor(hex: $0).cgColor }
        shape.lineWidth = width
        shape.lineCap = .round
        shape.shadowOpacity = shadow > 0 ? 0.35 : 0
        shape.shadowRadius = shadow
        shape.shadowOffset = CGSize(width: 0, height: -shadow / 3)
        layer?.addSublayer(shape)
        return shape
    }
}
