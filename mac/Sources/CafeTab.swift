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
    private var timer: Timer?
    private(set) var panel: Notice?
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
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.look(at: .now) }
        }
        timer?.tolerance = 5
    }

    func look(at now: Date) {
        guard var visit else { return }
        guard !visit.isOver(at: now) else { return leave() }
        visit.measure(meter(), at: now)
        // 자리를 비웠으면 돌아온 다음에 알린다.
        let remind = remindAfter > 0 && !isAway() && visit.shouldRemind(after: remindAfter, at: now)
        self.visit = visit
        guard remind, let last = visit.drinks.last else { return }
        FanWatch.nudge()
        panel?.close()
        panel = Notice(
            "음료 시킨 지 \(Words.time(now.timeIntervalSince(last))) 됐어요", "더 있을 거라면 한 잔 더 어때요?",
            symbol: "cup.and.saucer.fill", button: "주문했어요", seconds: 30
        ) { [weak self] in self?.order() }
    }

    func order(at now: Date = .now) {
        look(at: now)
        if visit == nil { visit = Visit(at: now, counter: meter()) } else { visit?.order(at: now) }
        panel?.close()
    }

    func leave() {
        visit = nil
        panel?.close()
        window?.close()
        window = nil
    }

    func summary(at now: Date = .now) -> String {
        guard let visit, let last = visit.drinks.last else { return "음료를 주문했다면 아래를 눌러 주세요" }
        let cost = visit.won.map { ", 전기 \(Words.won($0))" } ?? ""
        return "\(visit.drinks.count)잔째, 마지막 주문 \(Words.time(now.timeIntervalSince(last))) 전\(cost)"
    }

    func showReceipt(at now: Date = .now) {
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
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        self.window = window
    }

    private static func copy(_ paper: Receipt) {
        guard let image = picture(of: paper) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([image])
    }

    static func picture(of paper: Receipt) -> NSImage? {
        let renderer = ImageRenderer(content: paper)
        renderer.scale = 3
        return renderer.nsImage
    }
}

/// 영수증 종이
struct Receipt: View {
    let visit: Visit
    let now: Date

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "cup.and.saucer.fill").font(.system(size: 26))
            Text("카페 영수증").font(.system(size: 20, weight: .bold))
            Text(visit.startedAt.formatted(.dateTime.locale(Locale(identifier: "ko_KR")).year().month().day().hour().minute()))
                .font(.system(size: 11)).foregroundStyle(.black.opacity(0.6))
            line
            row("머문 시간", Words.time(now.timeIntervalSince(visit.startedAt)))
            row("음료", "\(visit.drinks.count)잔")
            row("콘센트로 쓴 전기", visit.wattHours.map { String(format: "%.1fWh", $0) } ?? "재지 못함")
            line
            HStack(alignment: .firstTextBaseline) {
                Text("전기요금").font(.system(size: 15, weight: .bold))
                Spacer()
                Text(visit.won.map(Words.won) ?? "-").font(.system(size: 24, weight: .heavy)).monospacedDigit()
            }
            if let left = Words.coffee(visit, at: now) {
                Text("4,500원짜리 커피 한 잔 값이면\n이 맥을 \(left) 더 쓸 수 있어요")
                    .font(.system(size: 12, weight: .medium)).multilineTextAlignment(.center).padding(.top, 4)
            }
            line
            Text("1kWh에 \(Int(Visit.wonPerKWh))원으로 어림했어요\n카페 모드 · \(Links.short)").font(.system(size: 10)).multilineTextAlignment(.center).foregroundStyle(.black.opacity(0.55))
        }
        .foregroundStyle(.black)
        .padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 30)
        // 창이 낮아도 글이 잘리지 않게 한다.
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 290)
        .background(Color(red: 0.99, green: 0.98, blue: 0.95))
        .clipShape(Torn())
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack { Text(name); Spacer(); Text(value).monospacedDigit() }.font(.system(size: 13))
    }

    private var line: some View {
        Line().stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(.black.opacity(0.4)).frame(height: 1).padding(.vertical, 3)
    }

    private struct Line: Shape {
        func path(in box: CGRect) -> Path { Path { $0.move(to: box.origin); $0.addLine(to: CGPoint(x: box.maxX, y: box.minY)) } }
    }

    /// 아래쪽을 톱니처럼 뜯은 모양
    private struct Torn: Shape {
        func path(in box: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: box.minX, y: box.minY))
                path.addLine(to: CGPoint(x: box.maxX, y: box.minY))
                let teeth = 29, step = box.width / CGFloat(teeth)
                for n in 0...teeth * 2 { path.addLine(to: CGPoint(x: box.maxX - CGFloat(n) * step / 2, y: box.maxY - (n % 2 == 0 ? 7 : 0))) }
                path.closeSubpath()
            }
        }
    }
}
