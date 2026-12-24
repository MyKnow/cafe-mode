import AppKit

/// 자리 비움을 시작하고 끝낸다. 화면(Cover), 카메라(PeopleWatcher), 주인 확인(Owner)을 여기서 잇는다.
@MainActor
final class Away {
    enum Mode {
        case real
        /// 잠그지 않고 30초 뒤에 저절로 걷힌다. esc를 누르면 바로 걷힌다.
        case trial
    }

    /// 자리 비우기를 누른 때부터 화면이 다 걷힐 때까지 true이다.
    private(set) var isOn = false
    /// 자리 비우기를 눌렀지만 주인이 아직 앉아 있어서 덮지 않은 상태
    private(set) var isArmed = false
    /// 주인이 자리에 없다고 볼지. 덮기를 기다리는 동안은 아직 앉아 있으므로 false이다.
    var isAway: Bool { isOn && !isArmed }

    private var mode = Mode.real
    private var message = ""
    private var usesCamera = true
    private let watcher = PeopleWatcher()
    private var isWatching = false
    private let loadOwner: () -> OwnerFace?
    private var owner: OwnerFace?
    private var timer: Timer?

    // 덮기 전에 주인이 뜨기를 기다릴 때 쓴다.
    private var armedAt: TimeInterval = 0
    private var leaving: LeavingRules?
    private(set) var hint: Hint?

    // 덮은 동안에 쓴다.
    private(set) var cover: Cover?
    private(set) var rules: AwayRules?
    private var faceRules: FaceRules?
    private var fingerprint: Fingerprint?
    private var fingerprintWait: Task<Void, Never>?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var awake: StayAwake?
    private var lastApp: NSRunningApplication?
    /// 맥을 잠그는 중이거나 화면을 걷는 중. 이때는 카메라에 보인 것에 반응하지 않고, 또 잠그지도 않는다.
    private var isResting = false
    private var log = OpeningLog()

    private var now: TimeInterval { .uptime }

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
        timer = .every(0.25, for: self) { $0.waitTick() }
        guard camera else { return }
        await watch()
        if isArmed, !isWatching { put() }
    }

    // MARK: 덮기 전

    private func waitTick() {
        guard isArmed else { return }
        if LockScreen.isShowing { return disarm() }
        // 일어나면서 건드린 것까지 취소로 치지 않도록 처음 몇 초는 넘긴다.
        if wasUsed(since: armedAt) { return disarm(saying: "맥을 써서 자리 비우기를 취소했어요.") }
        if mode == .trial, now >= armedAt + AwayRules.trial { return disarm(saying: "자리를 뜨지 않아서 체험을 끝냈어요.") }
        coverIfLeft()
    }

    private func coverIfLeft() {
        if isArmed, leaving?.hasLeft(at: now) == true { put() }
    }

    private func disarm(saying text: String? = nil) {
        stopWaiting(saying: text)
        watcher.stop()
        isWatching = false
        isOn = false
    }

    private func stopWaiting(saying text: String? = nil) {
        isArmed = false
        leaving = nil
        timer?.invalidate()
        hint?.close(saying: text)
        hint = nil
    }

    // MARK: 덮기

    private func put() {
        stopWaiting()
        lastApp = NSWorkspace.shared.frontmostApplication
        // 독과 메뉴 막대를 가리고 앱 전환을 막으려면 잠깐 일반 앱이 되어야 한다.
        NSApp.setActivationPolicy(.regular)
        rules = AwayRules(startedAt: now)
        faceRules = owner == nil ? nil : FaceRules()
        log = OpeningLog()
        raise()
        NSApp.presentationOptions = mode == .real
            ? [.hideDock, .hideMenuBar, .disableAppleMenu, .disableProcessSwitching, .disableForceQuit,
               .disableSessionTermination, .disableHideApplication]
            : [.hideDock, .hideMenuBar]
        awake = StayAwake("자리 비움 화면")
        observe()
        timer = .every(0.25, for: self) { $0.tick() }
    }

    /// 모든 모니터에 화면을 올리고 지문을 받기 시작한다.
    private func raise() {
        fingerprint = mode == .real ? Fingerprint() : nil
        let cover = Cover()
        self.cover = cover
        cover.onTouch = { [weak self] in self?.touched() }
        cover.onPassword = { [weak self] in self?.lock() }
        cover.onEscape = mode == .trial ? { [weak self] in self?.finish() } : nil
        cover.show(
            message: message, fingerprint: fingerprint?.view,
            note: mode == .trial ? "체험 중이에요. 30초 뒤에 저절로 걷히고, esc를 누르면 바로 걷혀요." : nil
        )
        showWatching()
        fingerprintWait?.cancel()
        fingerprintWait = Task { [weak self] in
            guard let fingerprint = self?.fingerprint else { return }
            if await fingerprint.waitForOwner(onStranger: { self?.touched() }) {
                self?.finish()
            } else if !Task.isCancelled {
                self?.cover?.removeFingerprint()
            }
        }
    }

    private func observe() {
        let lock = DistributedNotificationCenter.default()
        on(LockScreen.locked, from: lock) { $0.rest() }
        on(LockScreen.unlocked, from: lock) { $0.finish() }
        // 모니터를 꽂거나 빼면 빈 곳이 생기지 않게 다시 덮는다.
        on(NSApplication.didChangeScreenParametersNotification, from: .default) { $0.recover() }
    }

    private func on(_ name: Notification.Name, from center: NotificationCenter, _ action: @escaping @MainActor @Sendable (Away) -> Void) {
        let observer = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self { action(self) } }
        }
        observers.append((center, observer))
    }

    private func recover() {
        guard let old = cover, old.windows.map(\.frame) != Cover.places() else { return }
        fingerprint?.stop()
        raise()
        Task { await old.hide() }
    }

    // MARK: 카메라

    private func watch() async {
        watcher.readsFaces = owner != nil
        watcher.hurries = true
        watcher.onLook = { [weak self] in self?.saw($0) }
        isWatching = await watcher.start()
        guard isOn, !isResting else { return watcher.stop() }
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
        guard let cover, !isResting else { return }
        log.saw(look.faces.first, owner: owner, at: now)
        cover.tell("setPeople", look.people.map { ["x": $0.x, "y": $0.y, "size": $0.size] })
        if faceRules?.saw(likeness: likeness) == true { finish(byFace: true) }
    }

    // MARK: 누가 만졌을 때

    private func tick() {
        guard let rules, !isResting else { return }
        if mode == .trial {
            if now >= rules.startedAt + AwayRules.trial { finish() }
        } else if rules.shouldLock(at: now) {
            return lock()
        }
        // 시스템 창이 키보드를 가져가면 누른 키가 이 앱으로 오지 않는다. 그래도 만진 것은 알아챈다.
        if wasUsed(since: rules.startedAt) { touched() }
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

    /// 방금 누가 맥을 썼는지. start 바로 뒤의 손을 떼는 움직임은 치지 않는다.
    private func wasUsed(since start: TimeInterval) -> Bool {
        Self.secondsSinceUse() < min(0.3, now - start - AwayRules.settling)
    }

    /// 커서만 움직인 것은 세지 않는다. 테이블이 흔들려도 움직이기 때문이다.
    /// 점검할 때만 바꾼다.
    static var secondsSinceUse: () -> TimeInterval = {
        [CGEventType.keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel]
            .map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? 0
    }

    /// 맥의 진짜 잠금 화면을 띄운다. 주인이 거기서 열고 들어오면 자리 비움도 끝난다.
    private func lock() {
        guard !isResting else { return }
        rest()
        guard LockScreen.show() else { return askSystem() }
        Task {
            try? await Task.sleep(for: .seconds(3))
            if cover != nil, !LockScreen.isShowing { askSystem() }
        }
    }

    /// 맥이 잠기면 이 화면은 보이지 않으니 카메라를 끄고, 화면이 꺼지는 것도 막지 않는다.
    private func rest(keepWatching: Bool = false) {
        isResting = true
        if !keepWatching { watcher.stop() }
        isWatching = false
        cover?.tell("setWatching", false)
        awake = nil
    }

    /// 잠금 화면을 띄우지 못했을 때 쓰는 길. 맥의 암호 창이 보이도록 화면을 한 단계 내린다.
    private func askSystem() {
        cover?.setLevel(.normal)
        Task {
            if await Owner.confirm("자리 비움 화면 걷기") { return finish() }
            cover?.setLevel(.shielding)
            rules = AwayRules(startedAt: now)
            isResting = false
            if usesCamera { await watch() }
        }
    }

    // MARK: 걷기

    func finish(byFace: Bool = false) {
        guard isOn, let cover else { return }
        let staysAlert = byFace && mode == .real
        let openedAt = now
        if byFace { log.write(openedAt: openedAt, coveredAt: rules?.startedAt ?? openedAt) }
        self.cover = nil
        timer?.invalidate()
        observers.forEach { $0.0.removeObserver($0.1) }
        observers = []
        fingerprintWait?.cancel()
        fingerprint?.stop()
        rest(keepWatching: staysAlert)
        // 기다리게 하지 않는다. 쓰던 앱부터 돌려주고, 반기는 표정은 화면이 걷히는 동안에만 보여 준다.
        cover.tell("welcome")
        NSApp.presentationOptions = []
        lastApp?.comeBack()
        Task {
            await cover.hide()
            NSApp.setActivationPolicy(.accessory)
            rules = nil
            faceRules = nil
            isResting = false
            isOn = false
            if staysAlert { await coverAgainIfLeft(openedAt: openedAt) }
        }
    }

    /// 얼굴로 열렸는데 아무것도 누르지 않고 자리를 뜨면 다시 덮는다.
    /// 물건만 집으러 왔다가 가거나, 나가다가 실수로 건드려 열린 경우이다.
    private func coverAgainIfLeft(openedAt: TimeInterval) async {
        leaving = LeavingRules(startedAt: now)
        while now < openedAt + AwayRules.afterOpening {
            try? await Task.sleep(for: .seconds(0.25))
            guard !isOn else { return }
            // 쓰기 시작했거나, 덮개를 닫아 맥이 잠긴 경우
            if Self.secondsSinceUse() < now - openedAt || LockScreen.isShowing { break }
            if leaving?.hasLeft(at: now) == true { return await start(.real, message: message, camera: usesCamera, waits: false) }
        }
        leaving = nil
        watcher.stop()
    }
}
