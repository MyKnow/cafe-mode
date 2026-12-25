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
    /// "아직 괜찮아요"를 눌러 올려 둔 기준. 같은 속도라도 맥과 사람마다 소리가 다르게 들려서 써 보며 맞춘다. 올린 적이 없으면 0이다.
    @Saved("fanRaised") private var raised = 0.0

    private var limit: Double? { level.limit.map { max($0, raised) } }
    /// 올려 둔 기준. 고른 기준 그대로이면 nil이다.
    var raisedLimit: Double? { level.limit.flatMap { raised > $0 ? raised : nil } }

    /// 설정에서 고른 기준으로 맞춘다. 올려 둔 것은 잊는다.
    func choose(_ new: FanLevel) {
        raised = 0
        level = new
    }

    /// 방금 들은 만큼은 괜찮다고 보고, 그보다 조금 더 커지면 다시 알린다.
    private func raise(over heard: Double) {
        guard let limit else { return }
        raised = min(FanRules.highest, max(limit, heard) + FanRules.raiseBy)
        rules = FanRules()
        show("기준을 올렸어요", "팬이 이보다 더 시끄러워지면 알려 드릴게요. 설정에서 되돌릴 수 있어요.", seconds: 8)
    }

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
        guard let limit else { return }
        // 자리를 비웠으면 들을 사람도 볼 사람도 없다.
        guard !isAway() else { return rules.pause() }
        let effort = effort
        if rules.saw(effort, limit: limit, at: now) { Task { await tell(heard: effort) } }
    }

    private var effort: Double { read().map(\.effort).max() ?? 0 }

    /// 패널과 설정 창에 보여 줄 지금 상태
    var summary: String {
        guard let fan = read().max(by: { $0.effort < $1.effort }) else { return "팬 속도를 읽지 못했어요" }
        guard fan.now >= 1 else { return "지금 팬이 멈춰 있어요" }
        let feel = fan.effort < 0.2 ? "조용한 편" : fan.effort < 0.5 ? "조금 들릴 만함" : "시끄러운 편"
        return "지금 \(Int(fan.now).formatted())rpm, \(feel)"
    }

    /// heard는 알리게 만든 팬 소리이다. 설정에서 미리 볼 때는 nil이고, 그때는 괜찮다고 해도 기준을 바꾸지 않는다.
    func tell(heard: Double? = nil) async {
        let list = list
        let text = await Task.detached { list() }.value
        let busy = BusyProgram.busiest(in: text, user: getuid(), except: getpid())
        Notice.nudge()
        // 더 올릴 수 없을 만큼 올렸으면 단추를 빼고, 알림이 싫으면 끄도록 둔다.
        let fine: Notice.Other? = (limit ?? 0) >= FanRules.highest ? nil : ("아직 괜찮아요", { [weak self] in
            guard let self, let heard else { return }
            raise(over: max(heard, effort))
        })
        guard let busy else {
            return show("팬 소리가 커졌어요", "CPU를 많이 쓰는 프로그램은 없어요. 그래픽 작업 중이거나 바람구멍이 막혔을 수 있어요.", fine: fine)
        }
        let use = "\(busy.name)에서 CPU를 많이 쓰고 있어요 (\(Int(busy.cpu))%)."
        // 맥이 돌아가는 데 필요한 것은 건드리지 않는다.
        guard !busy.mine.isEmpty else { return show("팬 소리가 커졌어요", use, fine: fine) }
        show("팬 소리가 커졌어요", use, "조용히 시키기", fine: fine) { [weak self] in self?.calm(busy) }
    }

    private func show(
        _ title: String, _ detail: String, _ button: String? = nil, fine: Notice.Other? = nil, seconds: Double = 30, _ action: (() -> Void)? = nil
    ) {
        notice?.close()
        notice = Notice(title, detail, symbol: "fan.fill", button: button, other: fine, seconds: seconds, action: action)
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
