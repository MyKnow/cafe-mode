import AppKit
import IOKit.pwr_mgt
import LocalAuthentication
import os

/// 자리 비움을 시작하고 끝낸다. 화면(Cover), 카메라(PeopleWatcher), 주인 확인(Owner)을 여기서 잇는다.
@MainActor
final class Away {
    enum Mode {
        case real
        /// 잠그지 않고 30초 뒤에 저절로 걷힌다. esc를 누르면 바로 걷힌다.
        case trial
    }

    private(set) var isOn = false
    private(set) var cover: Cover?
    private(set) var rules: AwayRules?
    private var mode = Mode.real
    private var message = ""
    private var usesCamera = true
    private let watcher = PeopleWatcher()
    private var isWatching = false
    private let loadOwner: () -> OwnerFace?
    private var owner: OwnerFace?
    private var faceRules: FaceRules?
    private var leaving: LeavingRules?
    /// 자리 비우기를 눌렀지만 주인이 아직 앉아 있어서 덮지 않은 상태
    private(set) var isArmed = false
    private var armedAt: TimeInterval = 0
    private(set) var hint: Hint?
    private var fingerprint: Fingerprint?
    private var waiting: Task<Void, Never>?
    private var timer: Timer?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var awake = IOPMAssertionID(0)
    private var lastApp: NSRunningApplication?
    private var isLocking = false
    /// 가까운 얼굴이 나타난 뒤로 본 것들. 얼굴로 여는 데 오래 걸렸을 때 까닭을 찾는 데 쓴다.
    private var sights: [(at: TimeInterval, width: Double, turn: Double, likeness: Float)] = []

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    init(loadOwner: @escaping () -> OwnerFace? = { OwnerFace.current }) {
        self.loadOwner = loadOwner
    }

    /// 얼굴을 등록했다면 바로 덮지 않고, 주인이 자리를 뜰 때까지 지켜보다가 덮는다.
    /// 그렇지 않으면 떠났는지 알 수 없으니 바로 덮는다. waits는 점검하거나 다시 덮을 때만 정한다.
    func start(_ mode: Mode, message: String, camera: Bool = true, waits: Bool? = nil) async {
        // 기다리는 중에 다시 눌렀으면 처음부터 다시 기다린다.
        if isArmed { disarm() }
        guard !isOn else { return }
        isOn = true
        self.mode = mode
        self.message = message
        usesCamera = camera
        let mayWatch = camera ? await PeopleWatcher.askPermission() : false
        owner = loadOwner()
        guard waits ?? (mayWatch && owner != nil) else {
            put()
            if mayWatch { await watch() }
            return
        }
        isArmed = true
        armedAt = now
        leaving = LeavingRules(startedAt: now)
        hint = Hint("자리를 뜨면 화면을 덮을게요. 맥을 다시 쓰면 취소돼요.")
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.waitTick() }
        }
        guard camera else { return }
        await watch()
        if isArmed, !isWatching { put() }
    }

    private func waitTick() {
        guard isArmed else { return }
        if LockScreen.isShowing { return disarm() }
        // 일어나면서 건드린 것까지 취소로 치지 않도록 처음 몇 초는 넘긴다.
        if Self.secondsSinceUse() < min(0.3, now - armedAt - AwayRules.settling) { return disarm(saying: "맥을 써서 자리 비우기를 취소했어요.") }
        if mode == .trial, now >= armedAt + 30 { return disarm(saying: "자리를 뜨지 않아서 체험을 끝냈어요.") }
        coverIfLeft()
    }

    private func coverIfLeft() {
        if isArmed, leaving?.hasLeft(at: now) == true { put() }
    }

    private func disarm(saying text: String? = nil) {
        isArmed = false
        leaving = nil
        timer?.invalidate()
        hint?.close(saying: text)
        hint = nil
        watcher.stop()
        isWatching = false
        isOn = false
    }

    /// 화면을 덮는다.
    private func put() {
        isArmed = false
        leaving = nil
        timer?.invalidate()
        hint?.close()
        hint = nil
        lastApp = NSWorkspace.shared.frontmostApplication

        // 독과 메뉴 막대를 가리고 앱 전환을 막으려면 잠깐 일반 앱이 되어야 한다.
        NSApp.setActivationPolicy(.regular)
        fingerprint = mode == .real ? Fingerprint() : nil
        rules = AwayRules(startedAt: now)
        faceRules = owner == nil ? nil : FaceRules()
        sights = []
        cover = Cover()
        raise()
        NSApp.presentationOptions = mode == .real
            ? [.hideDock, .hideMenuBar, .disableAppleMenu, .disableProcessSwitching, .disableForceQuit,
               .disableSessionTermination, .disableHideApplication]
            : [.hideDock, .hideMenuBar]
        // 화면이 꺼지면 맥 설정에 따라 잠겨 버리므로, 이 화면이 떠 있는 동안에는 켜 둔다.
        IOPMAssertionCreateWithName(
            kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "자리 비움 화면" as CFString, &awake
        )
        observe()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    private func raise() {
        guard let cover else { return }
        cover.onTouch = { [weak self] in self?.touched() }
        cover.onPassword = { [weak self] in self?.lock() }
        cover.onEscape = mode == .trial ? { [weak self] in self?.finish() } : nil
        cover.show(
            message: message, fingerprint: fingerprint?.view,
            note: mode == .trial ? "체험 중이에요. 30초 뒤에 저절로 걷히고, esc를 누르면 바로 걷혀요." : nil
        )
        showWatching()
        waiting?.cancel()
        waiting = Task { [weak self] in
            guard let fingerprint = self?.fingerprint else { return }
            if await fingerprint.waitForOwner(onStranger: { self?.touched() }) {
                self?.finish()
            } else if !Task.isCancelled {
                self?.cover?.windows.forEach { $0.removeFingerprint() }
            }
        }
    }

    private func watch() async {
        watcher.readsFaces = owner != nil
        watcher.hurries = true
        watcher.onLook = { [weak self] look in
            MainActor.assumeIsolated { self?.saw(look) }
        }
        isWatching = await watcher.start()
        guard isOn, !isLocking else { return watcher.stop() }
        showWatching()
    }

    /// 카메라가 켜져 있을 때만 카메라 안내와 얼굴로 여는 방법을 보여 준다.
    private func showWatching() {
        cover?.tell("setWatching", isWatching)
        guard isWatching, owner != nil else { return }
        cover?.offerFace(note: mode == .trial ? "체험 중이에요. 돌아와서 화면을 보면 얼굴로 열려요. esc를 누르면 바로 걷혀요." : nil)
    }

    /// 카메라로 한 번 볼 때마다 불린다.
    func saw(_ look: Look) {
        let likeness = owner?.likeness(in: look.faces)
        leaving?.saw(likeness: likeness, seatTaken: look.seatIsTaken, at: now)
        coverIfLeft()
        guard let cover, !isLocking else { return }
        remember(look)
        cover.tell("setPeople", look.people.map { ["x": $0.x, "y": $0.y, "size": $0.size] })
        if faceRules?.saw(likeness: likeness) == true { finish(byFace: true) }
    }

    private func remember(_ look: Look) {
        guard let owner, let face = look.faces.first else { return sights = [] }
        sights.append((now, face.width, face.turn, owner.likeness(to: face)))
        // 얼굴이 언제 나타났는지 알아야 하므로 처음 것은 남긴다. 그래서 길어지면 처음 것과 다음 것 사이가 빈다.
        if sights.count > 40 { sights.remove(at: 1) }
    }

    /// 얼굴로 여는 데 걸린 시간을 맥의 시스템 기록에 한 줄 남긴다. 사진이나 얼굴 특징은 들어가지 않는다.
    /// 숫자 넷은 차례로 몇 초 전, 얼굴 너비(%), 고개 방향(도), 닮은 점수이다.
    private func logOpening() {
        let steps = sights.map { String(format: "%.2f %.0f %.0f %.0f", now - $0.at, $0.width * 100, $0.turn, $0.likeness * 100) }
        Logger(subsystem: "local.cafe-mode", category: "face").notice(
            "얼굴이 나타난 지 \(self.now - (self.sights.first?.at ?? self.now), format: .fixed(precision: 2))초 만에 열림, 덮은 지 \(self.now - (self.rules?.startedAt ?? self.now), format: .fixed(precision: 2))초 | \(steps.joined(separator: " | "), privacy: .public)"
        )
    }

    private func observe() {
        let lock = DistributedNotificationCenter.default()
        observers.append((lock, lock.addObserver(forName: LockScreen.locked, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.rest() }
        }))
        observers.append((lock, lock.addObserver(forName: LockScreen.unlocked, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.finish() }
        }))
        // 모니터를 꽂거나 빼면 빈 곳이 생기지 않게 다시 덮는다.
        let screens = NotificationCenter.default
        observers.append((screens, screens.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.recover() }
        }))
    }

    private func recover() {
        guard let old = cover, old.windows.map(\.frame) != Cover.places() else { return }
        fingerprint?.stop()
        fingerprint = mode == .real ? Fingerprint() : nil
        cover = Cover()
        raise()
        Task { await old.hide() }
    }

    private func tick() {
        guard let rules, !isLocking else { return }
        if mode == .trial {
            if now >= rules.startedAt + 30 { finish() }
        } else if rules.shouldLock(at: now) {
            return lock()
        }
        // 시스템 창이 키보드를 가져가면 누른 키가 이 앱으로 오지 않는다. 그래도 만진 것은 알아챈다.
        if Self.secondsSinceUse() < min(0.3, now - rules.startedAt - AwayRules.settling) { touched() }
        cover?.takeFocus()
    }

    private func touched() {
        guard let startedAt = rules?.startedAt, now >= startedAt + AwayRules.settling else { return }
        if mode == .trial {
            cover?.tell("touched")
        } else if rules?.touched(at: now) == true {
            cover?.tell("touched", AwayRules.patience)
            cover?.emphasizeUnlock()
        }
    }

    /// 맥이 잠기면 이 화면은 보이지 않으니 카메라를 끄고, 화면이 꺼지는 것도 막지 않는다.
    private func rest(keepWatching: Bool = false) {
        isLocking = true
        if !keepWatching { watcher.stop() }
        isWatching = false
        cover?.tell("setWatching", false)
        if awake != 0 { IOPMAssertionRelease(awake) }
        awake = 0
    }

    /// 맥의 진짜 잠금 화면을 띄운다. 주인이 거기서 열고 들어오면 자리 비움도 끝난다.
    private func lock() {
        guard !isLocking else { return }
        rest()
        guard LockScreen.show() else { return askSystem() }
        Task {
            try? await Task.sleep(for: .seconds(3))
            if cover != nil, !LockScreen.isShowing { askSystem() }
        }
    }

    /// 잠금 화면을 띄우지 못했을 때 쓰는 길. 맥의 암호 창이 보이도록 화면을 한 단계 내린다.
    private func askSystem() {
        cover?.setLevel(.normal)
        Task {
            let owner = try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "자리 비움 화면 걷기")
            if owner == true { return finish() }
            cover?.setLevel(NSWindow.Level(rawValue: Int(CGShieldingWindowLevel())))
            rules = AwayRules(startedAt: now)
            isLocking = false
            if usesCamera { await watch() }
        }
    }

    func finish(byFace: Bool = false) {
        guard isOn, let cover else { return }
        let staysAlert = byFace && mode == .real
        let openedAt = now
        if byFace { logOpening() }
        self.cover = nil
        timer?.invalidate()
        observers.forEach { $0.0.removeObserver($0.1) }
        observers = []
        waiting?.cancel()
        fingerprint?.stop()
        rest(keepWatching: staysAlert)
        // 기다리게 하지 않는다. 쓰던 앱부터 돌려주고, 반기는 표정은 화면이 걷히는 동안에만 보여 준다.
        cover.tell("welcome")
        NSApp.presentationOptions = []
        if let lastApp {
            NSApp.yieldActivation(to: lastApp)
            lastApp.activate()
        }
        Task {
            await cover.hide()
            NSApp.setActivationPolicy(.accessory)
            rules = nil
            faceRules = nil
            isLocking = false
            isOn = false
            if staysAlert { await coverAgainIfLeft(openedAt: openedAt) }
        }
    }

    /// 얼굴로 열렸는데 아무것도 누르지 않고 자리를 뜨면 다시 덮는다.
    /// 물건만 집으러 왔다가 가거나, 나가다가 실수로 건드려 열린 경우이다.
    private func coverAgainIfLeft(openedAt: TimeInterval) async {
        leaving = LeavingRules(startedAt: now)
        while now < openedAt + 60 {
            try? await Task.sleep(for: .seconds(0.25))
            guard !isOn else { return }
            // 쓰기 시작했거나, 덮개를 닫아 맥이 잠긴 경우
            if Self.secondsSinceUse() < now - openedAt || LockScreen.isShowing { break }
            if leaving?.hasLeft(at: now) == true { return await start(.real, message: message, camera: usesCamera, waits: false) }
        }
        leaving = nil
        watcher.stop()
    }

    /// 커서만 움직인 것은 세지 않는다. 테이블이 흔들려도 움직이기 때문이다.
    /// 점검할 때만 바꾼다.
    static var secondsSinceUse: () -> TimeInterval = {
        [CGEventType.keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel]
            .map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? 0
    }
}
