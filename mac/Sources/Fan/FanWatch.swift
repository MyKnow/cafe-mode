import Foundation

/// 팬을 지켜보다가 시끄러워지면 알리고, 원하면 원인이 된 프로그램을 조용히 시킨다.
@MainActor
final class FanWatch {
    /// 조용히 시킨 것을 잊어도 이만큼(초) 지나면 되돌린다.
    static let calmLimit: TimeInterval = 30 * 60

    private let read: () -> [Fan]
    private let isAway: () -> Bool
    private let list: @Sendable () -> String
    private var rules = FanRules()
    private(set) var notice: Notice?
    private(set) var calmed: CalmedProgram?
    private var restoring: Task<Void, Never>?

    @Saved("fanLevel") var level = FanLevel.normal {
        didSet {
            if level == .off, oldValue != .off { levelBefore = oldValue }
            rules = FanRules()
        }
    }
    @Saved("fanLevelBefore") private var levelBefore = FanLevel.normal

    /// 껐다 켜면 전에 고른 기준으로 돌아온다.
    var isOn: Bool {
        get { level != .off }
        set { if newValue != isOn { level = newValue ? levelBefore : .off } }
    }

    /// 팬이 없는 맥이면 nil이다.
    convenience init?(isAway: @escaping () -> Bool) {
        guard let reader = FanReader() else { return nil }
        self.init(read: reader.read, isAway: isAway, list: { BusyProgram.list() })
    }

    init(read: @escaping () -> [Fan], isAway: @escaping () -> Bool, list: @escaping @Sendable () -> String) {
        self.read = read
        self.isAway = isAway
        self.list = list
    }

    func start() {
        Timer.every(3, tolerance: 1, for: self) { $0.look(at: .uptime) }
    }

    func look(at now: TimeInterval) {
        guard let limit = level.limit else { return }
        // 자리를 비웠으면 들을 사람도 볼 사람도 없다.
        guard !isAway() else { return rules.pause() }
        let effort = read().map(\.effort).max() ?? 0
        if rules.saw(effort, limit: limit, at: now) { Task { await tell() } }
    }

    /// 패널과 설정 창에 보여 줄 지금 상태
    var summary: String {
        guard let fan = read().max(by: { $0.effort < $1.effort }) else { return "팬 속도를 읽지 못했어요" }
        guard fan.now >= 1 else { return "지금 팬이 멈춰 있어요" }
        let feel = fan.effort < 0.2 ? "조용한 편" : fan.effort < 0.5 ? "조금 들릴 만함" : "시끄러운 편"
        return "지금 \(Int(fan.now).formatted())rpm, \(feel)"
    }

    func tell() async {
        let list = list
        let text = await Task.detached { list() }.value
        let busy = BusyProgram.busiest(in: text, user: getuid(), except: getpid())
        Notice.nudge()
        guard let busy else {
            return show("팬 소리가 커졌어요", "CPU를 많이 쓰는 프로그램은 없어요. 그래픽 작업 중이거나 바람구멍이 막혔을 수 있어요.")
        }
        let use = "\(busy.name)에서 CPU를 많이 쓰고 있어요 (\(Int(busy.cpu))%)."
        // 맥이 돌아가는 데 필요한 것은 건드리지 않는다.
        guard !busy.mine.isEmpty else { return show("팬 소리가 커졌어요", use) }
        show("팬 소리가 커졌어요", use, "조용히 시키기") { [weak self] in self?.calm(busy) }
    }

    private func show(_ title: String, _ detail: String, _ button: String? = nil, _ action: (() -> Void)? = nil) {
        notice?.close()
        notice = Notice(title, detail, symbol: "fan.fill", button: button, seconds: 30, action: action)
    }

    private func calm(_ program: BusyProgram) {
        restore()
        calmed = CalmedProgram(program)
        guard calmed != nil else {
            return show("조용히 시키지 못했어요", "\(program.name)이(가) 이미 꺼졌거나 바꿀 수 없는 프로그램이에요.")
        }
        restoring = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.calmLimit))
            if !Task.isCancelled { self?.restore() }
        }
        show(
            "\(program.name) 속도를 낮췄어요", "느려질 수 있어요. 30분 뒤에 저절로 돌아오고, 패널에서도 되돌릴 수 있어요.",
            "되돌리기"
        ) { [weak self] in self?.restore() }
    }

    func restore() {
        restoring?.cancel()
        calmed?.restore()
        calmed = nil
    }
}
