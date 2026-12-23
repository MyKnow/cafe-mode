import AppKit

/// 팬을 지켜보다가 시끄러워지면 알리고, 원하면 원인이 된 프로그램을 조용히 시킨다.
@MainActor
final class FanWatch {
    /// 조용히 시킨 것을 잊어도 이만큼(초) 지나면 되돌린다.
    static let calmLimit: TimeInterval = 30 * 60

    private let read: () -> [Fan]
    private let isAway: () -> Bool
    private let list: @Sendable () -> String
    private var rules = FanRules()
    private var timer: Timer?
    private(set) var panel: Notice?
    private(set) var calmed: BusyProgram?
    private var restoring: Task<Void, Never>?

    var level: FanLevel {
        get { UserDefaults.standard.string(forKey: "fanLevel").flatMap(FanLevel.init) ?? .normal }
        set {
            if newValue == .off, level != .off { UserDefaults.standard.set(level.rawValue, forKey: "fanLevelBefore") }
            UserDefaults.standard.set(newValue.rawValue, forKey: "fanLevel")
            rules = FanRules()
        }
    }

    /// 껐다 켜면 전에 고른 기준으로 돌아온다.
    var isOn: Bool {
        get { level != .off }
        set {
            guard newValue != isOn else { return }
            level = newValue ? UserDefaults.standard.string(forKey: "fanLevelBefore").flatMap(FanLevel.init) ?? .normal : .off
        }
    }

    /// 팬이 없는 맥이면 nil이다.
    convenience init?(isAway: @escaping () -> Bool) {
        guard let reader = FanReader() else { return nil }
        self.init(read: reader.read, isAway: isAway, list: { FanWatch.output("/bin/ps", ["-Axo", "pid=,uid=,pcpu=,comm="]) ?? "" })
    }

    init(read: @escaping () -> [Fan], isAway: @escaping () -> Bool, list: @escaping @Sendable () -> String) {
        self.read = read
        self.isAway = isAway
        self.list = list
    }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.look(at: ProcessInfo.processInfo.systemUptime) }
        }
        timer?.tolerance = 1
    }

    func look(at now: TimeInterval) {
        guard let limit = level.limit else { return }
        // 자리를 비웠으면 들을 사람도 볼 사람도 없다.
        guard !isAway() else { return rules.pause() }
        let effort = read().map(\.effort).max() ?? 0
        if rules.saw(effort, limit: limit, at: now) { Task { await tell() } }
    }

    /// 패널과 메뉴에 보여 줄 지금 상태
    var summary: String {
        guard let fan = read().max(by: { $0.effort < $1.effort }) else { return "팬 속도를 읽지 못했어요" }
        guard fan.now >= 1 else { return "지금 팬이 멈춰 있어요" }
        let feel = fan.effort < 0.2 ? "조용한 편" : fan.effort < 0.5 ? "조금 들릴 만함" : "시끄러운 편"
        return "지금 \(Int(fan.now).formatted())rpm, \(feel)"
    }

    func tell(aloud: Bool = true) async {
        let list = list
        let text = await Task.detached { list() }.value
        let busy = BusyProgram.busiest(in: text, user: getuid(), except: getpid())
        if aloud { Self.nudge() }
        guard let busy else {
            return show("팬 소리가 커졌어요", "CPU를 많이 쓰는 프로그램은 없어요. 그래픽 작업 중이거나 바람구멍이 막혔을 수 있어요.")
        }
        let use = "\(busy.name)에서 CPU를 많이 쓰고 있어요 (\(Int(busy.cpu))%)."
        // 맥이 돌아가는 데 필요한 것은 건드리지 않는다.
        guard !busy.mine.isEmpty else { return show("팬 소리가 커졌어요", use) }
        show("팬 소리가 커졌어요", use, "조용히 시키기") { [weak self] in self?.calm(busy) }
    }

    private func show(_ title: String, _ detail: String, _ button: String? = nil, _ action: (() -> Void)? = nil) {
        panel?.close()
        panel = Notice(title, detail, symbol: "fan.fill", button: button, action: action)
    }

    /// 느리지만 열이 적게 나는 코어에서만 돌게 한다. 프로그램은 꺼지지 않고 느려지기만 한다.
    func calm(_ program: BusyProgram) {
        restore()
        var done = program
        done.mine = [:]
        for pid in program.mine.keys where Self.setCalm(true, pid) { done.mine[pid] = Self.path(of: pid) }
        guard !done.mine.isEmpty else { return show("조용히 시키지 못했어요", "\(program.name)이(가) 이미 꺼졌거나 바꿀 수 없는 프로그램이에요.") }
        calmed = done
        restoring = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.calmLimit))
            if !Task.isCancelled { self?.restore() }
        }
        show("\(program.name) 속도를 낮췄어요", "느려질 수 있어요. 30분 뒤에 저절로 돌아오고, 패널에서도 되돌릴 수 있어요.", "되돌리기") { [weak self] in self?.restore() }
    }

    func restore() {
        restoring?.cancel()
        guard let program = calmed else { return }
        calmed = nil
        // 그사이 꺼지고 번호를 다른 프로그램이 물려받았을 수 있어서 이름이 같은지 본다.
        for (pid, path) in program.mine where Self.path(of: pid) == path {
            _ = Self.setCalm(false, pid)
        }
    }

    private static func setCalm(_ calm: Bool, _ pid: Int32) -> Bool {
        // macOS의 taskpolicy -b 명령이 하는 일과 같다.
        setpriority(PRIO_DARWIN_PROCESS, id_t(pid), calm ? PRIO_DARWIN_BG : 0) == 0
    }

    private static func path(of pid: Int32) -> String {
        var name = [CChar](repeating: 0, count: 4096)
        return proc_pidpath(pid, &name, 4096) > 0 ? String(cString: name) : ""
    }

    /// 실패하면 nil이다.
    nonisolated private static func output(_ path: String, _ arguments: [String]) -> String? {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
    }

    /// 이어폰을 끼고 있으면 작은 소리를 낸다. 스피커로는 카페에 울리니 내지 않는다. 손을 올려 두었다면 트랙패드도 톡 친다.
    static func nudge() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        guard isPrivateListening, let sound = NSSound(named: "Glass") else { return }
        sound.volume = 0.4
        sound.play()
    }

    static var isPrivateListening: Bool { Sound.output.map(Sound.isEarphones) ?? false }
}
