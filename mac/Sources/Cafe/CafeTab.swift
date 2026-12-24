import AppKit
import SwiftUI

/// 음료 타이머와 전기요금을 맡고, 영수증을 보여 준다. 기록은 이 맥에만 두고 카페를 나가면 지운다.
@MainActor
final class CafeTab {
    static let choices: [(title: String, seconds: Double)] = [
        ("알리지 않기", 0), ("1시간마다", 3600), ("1시간 30분마다", 5400), ("2시간마다", 7200), ("3시간마다", 10800),
    ]

    private let store: UserDefaults
    private let meter: () -> Double?
    private let isAway: () -> Bool
    private(set) var notice: Notice?
    private(set) var window: NSWindow?
    private(set) var visit: Visit? {
        didSet { store.set(visit.flatMap { try? JSONEncoder().encode($0) }, forKey: "visit") }
    }

    var remindAfter: Double {
        get { store.object(forKey: "drinkReminder") as? Double ?? 7200 }
        set { store.set(newValue, forKey: "drinkReminder") }
    }

    init(store: UserDefaults = .standard, meter: @escaping () -> Double? = WallMeter.read, isAway: @escaping () -> Bool) {
        self.store = store
        self.meter = meter
        self.isAway = isAway
        visit = store.data(forKey: "visit").flatMap { try? JSONDecoder().decode(Visit.self, from: $0) }
    }

    func start() {
        look(at: .now)
        Timer.every(30, tolerance: 5, for: self) { $0.look(at: .now) }
    }

    func look(at now: Date) {
        guard var visit else { return }
        guard !visit.isOver(at: now) else { return leave() }
        visit.measure(meter(), at: now)
        // 자리를 비웠으면 돌아온 다음에 알린다.
        let remind = remindAfter > 0 && !isAway() && visit.shouldRemind(after: remindAfter, at: now)
        self.visit = visit
        guard remind, let last = visit.drinks.last else { return }
        Notice.nudge()
        notice?.close()
        notice = Notice(
            "음료 시킨 지 \(Words.time(now.timeIntervalSince(last))) 됐어요", "더 있을 거라면 한 잔 더 어때요?",
            symbol: "cup.and.saucer.fill", button: "주문했어요", seconds: 30
        ) { [weak self] in self?.order() }
    }

    func order(at now: Date = .now) {
        look(at: now)
        if visit == nil { visit = Visit(at: now, counter: meter()) } else { visit?.order(at: now) }
        notice?.close()
    }

    func leave() {
        visit = nil
        notice?.close()
        window?.close()
        window = nil
    }

    func showReceipt() {
        let now = Date.now
        look(at: now)
        guard let visit else { return }
        window?.close()
        let paper = Receipt(visit: visit, now: now)
        let view = VStack(spacing: 16) {
            paper.shadow(color: .black.opacity(0.35), radius: 14, y: 8)
            HStack {
                Button("이미지 복사") { Self.copy(paper) }
                Button("개발자도 한 잔") { NSWorkspace.shared.open(Links.coffee) }
                Button("카페에서 나가기") { [weak self] in self?.leave() }
            }
        }.padding(24).background(Color(red: 0.17, green: 0.12, blue: 0.09))
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "카페 영수증"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.comeToFront()
        self.window = window
    }

    private static func copy(_ paper: Receipt) {
        guard let image = paper.picture else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([image])
    }
}
