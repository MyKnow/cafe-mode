import AVFoundation
import Vision

/// 내장 카메라로 사람이 어디에 있는지 본다. 얼굴을 등록했다면 가까운 얼굴의 특징도 뽑는다.
/// 영상은 한 번 본 뒤 바로 버리고 저장하지 않는다.
/// 카메라와 관련된 값은 모두 queue에서만 만진다.
final class PeopleWatcher: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    /// start()를 부르기 전에 정해 둔다.
    var onLook: (@MainActor (Look) -> Void)?
    /// 얼굴을 비교할 일이 있을 때만 켠다. start()를 부르기 전에 정해 둔다.
    var readsFaces = false
    /// 가까운 얼굴이 나타나면 더 자주 본다. start()를 부르기 전에 정해 둔다.
    var hurries = false

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "cafe-mode.people")
    private let faces = VNDetectFaceRectanglesRequest()
    private let bodies = VNDetectHumanRectanglesRequest()
    private var nextLook: CFTimeInterval = 0
    private var pace = Pace()

    override init() {
        bodies.upperBodyOnly = true
    }

    /// 허락을 묻는 창이 자리 비움 화면에 가리지 않도록, 화면을 덮기 전에 부른다.
    static func askPermission() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }

    func start() async -> Bool {
        await withCheckedContinuation { done in
            queue.async { [self] in
                guard !session.inputs.isEmpty || connect() else { return done.resume(returning: false) }
                session.startRunning()
                done.resume(returning: session.isRunning)
            }
        }
    }

    func stop() {
        queue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func connect() -> Bool {
        // 가까이 있는 아이폰이 카메라로 잡히지 않도록 내장 카메라만 찾는다.
        let cameras = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera], mediaType: .video, position: .unspecified
        ).devices
        guard let camera = cameras.first, let input = try? AVCaptureDeviceInput(device: camera) else { return false }

        // 센터 스테이지는 화면이 사람을 따라다녀서, 켜져 있으면 누구든 늘 가운데에 있는 것처럼 보인다.
        AVCaptureDevice.centerStageControlMode = .app
        AVCaptureDevice.isCenterStageEnabled = false

        let output = AVCaptureVideoDataOutput()
        output.setSampleBufferDelegate(self, queue: queue)
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        guard session.canAddInput(input), session.canAddOutput(output) else { return false }
        session.addInput(input)
        session.addOutput(output)
        if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
        if let connection = output.connection(with: .video), connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = false
        }
        return true
    }

    func captureOutput(_: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from _: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        guard now >= nextLook, let image = CMSampleBufferGetImageBuffer(buffer) else { return }
        let look = look(at: image)
        nextLook = now + pace.rest(afterNearFace: hurries && !look.faces.isEmpty, at: now)
        DispatchQueue.main.async { [self] in onLook?(look) }
    }

    func look(at image: CVPixelBuffer) -> Look {
        let handler = VNImageRequestHandler(cvPixelBuffer: image)
        try? handler.perform([faces, bodies])
        let found = faces.results ?? []
        var look = Look(people: Person.from(faces: found.map(\.boundingBox), bodies: bodies.results?.map(\.boundingBox) ?? []))
        if readsFaces {
            // 옆에 일행이 있을 수 있어서 가까운 얼굴을 둘까지 본다.
            look.faces = found.filter { $0.boundingBox.width >= NearFace.narrowest }
                .sorted { $0.boundingBox.width > $1.boundingBox.width }.prefix(2)
                .compactMap { FaceReader.read($0, with: handler) }
        }
        return look
    }
}

/// 카메라를 얼마나 자주 볼지 정하는 규칙
struct Pace {
    /// 1초에 여덟 번이면 걸어가는 사람을 따라가기에 충분하다.
    static let calm: TimeInterval = 0.12
    /// 가까운 얼굴이 나타나면 이만큼(초)은 영상이 올 때마다 본다. 돌아온 주인을 기다리게 하지 않으려는 것이다.
    static let rush: TimeInterval = 3

    private var nearSince: TimeInterval?

    /// 방금 본 결과를 넣으면, 다음에 볼 때까지 쉴 시간을 돌려준다.
    mutating func rest(afterNearFace isNear: Bool, at now: TimeInterval) -> TimeInterval {
        nearSince = isNear ? nearSince ?? now : nil
        guard let nearSince, now - nearSince < Self.rush else { return Self.calm }
        return 0
    }
}
