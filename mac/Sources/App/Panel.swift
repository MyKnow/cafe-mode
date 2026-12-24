import SwiftUI

/// 패널에 보여 줄 지금 상태
struct PanelState: Equatable {
    enum Speaker { case waiting, guarding, dropped }
    struct Drink: Equatable {
        var count: Int
        var since: TimeInterval
        var won: Double?
        /// 다음 알림까지 남은 비율. 알리지 않기로 했으면 nil이다.
        var left: Double?
    }

    var hasFace = false
    var canUseFace = true
    /// 팬이나 내장 스피커가 없는 맥에서는 nil이고, 그 줄을 보여 주지 않는다.
    var fan: String?
    var fanIsOn = true
    var calmed: String?
    var speaker: Speaker?
    var speakerIsOn = true
    var drink: Drink?

    var awayHint: String {
        hasFace ? "자리를 뜨면 화면을 가리고, 돌아오면 얼굴로 열어요" : "화면을 바로 가리고, 지문이나 암호로 열어요"
    }

    var speakerHint: String {
        guard speakerIsOn else { return "꺼져 있어요" }
        return switch speaker {
        case .guarding: "이어폰 쓰는 중, 스피커를 막아 뒀어요"
        case .dropped: "연결이 끊겨 스피커를 막아 뒀어요"
        default: "이어폰을 쓰면 스피커를 막아 둬요"
        }
    }

    var drinkTitle: String { drink.map { "\($0.count)잔째" } ?? "카페 영수증" }

    var drinkHint: String {
        guard let drink else { return "음료 시간과 전기요금을 재 드려요" }
        return drink.since < 60 ? "방금 주문했어요" : "주문한 지 \(Words.time(drink.since)) 됐어요"
    }
}

extension PanelState.Drink {
    init?(_ visit: Visit?, remindAfter: Double, at now: Date) {
        guard let visit, let last = visit.drinks.last else { return nil }
        let since = max(0, now.timeIntervalSince(last))
        self.init(
            count: visit.drinks.count, since: since, won: visit.won,
            left: remindAfter > 0 ? max(0, 1 - since / remindAfter) : nil
        )
    }
}

/// 커피잔을 누르면 열리는 패널
struct Panel: View {
    @ObservedObject var model: Model<PanelState>
    private var state: PanelState { model.state }

    var body: some View {
        VStack(spacing: 10) {
            away
            if state.fan != nil || state.speaker != nil { guards }
            drink
            footer
        }
        .padding(12)
        .frame(width: 320)
    }

    private var away: some View {
        VStack(spacing: 8) {
            Button { model.do(.away) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "eyes").font(.system(size: 20))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("자리 비우기").font(.headline)
                        Text(state.awayHint).font(.caption).opacity(0.9)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(Filled(shape: RoundedRectangle(cornerRadius: 10)))
            if state.canUseFace, !state.hasFace {
                wide("얼굴 등록…", .enroll)
            }
        }
    }

    private var guards: some View {
        VStack(spacing: 0) {
            if let fan = state.fan {
                Row("fan.fill", "팬 소음 알림", fan, isOn: Binding { state.fanIsOn } set: { model.do(.fan($0)) })
                if let name = state.calmed { note("\(name) 속도를 낮춰 뒀어요", "되돌리기") { model.do(.restore) } }
            }
            if state.fan != nil, state.speaker != nil { Divider().padding(.leading, 44) }
            if state.speaker != nil {
                Row("headphones", "이어폰 끊김 방지", state.speakerHint, isOn: Binding { state.speakerIsOn } set: { model.do(.speaker($0)) })
                if state.speakerIsOn, state.speaker == .dropped { note("맥북에서 들어도 괜찮다면", "스피커로 듣기") { model.do(.listen) } }
            }
        }
        .card()
    }

    private func note(_ text: String, _ button: String, _ action: @escaping () -> Void) -> some View {
        HStack {
            Text(text).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Spacer()
            Button(button, action: action).controlSize(.small)
        }
        .padding(.leading, 44).padding(.trailing, 10).padding(.bottom, 9)
    }

    private var drink: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Glass(left: state.drink.map { $0.left ?? 1 } ?? 0).frame(width: 24, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(state.drinkTitle).font(.system(size: 13, weight: .medium))
                    Text(state.drinkHint).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if let drink = state.drink {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(drink.won.map(Words.won) ?? "-").font(.system(size: 17, weight: .bold)).monospacedDigit()
                        Text("전기요금").font(.caption).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            HStack {
                wide(state.drink == nil ? "음료 주문했어요" : "한 잔 더 주문했어요", .drink)
                if state.drink != nil { wide("영수증 보기", .receipt) }
            }
        }
        .padding(10)
        .card()
    }

    /// 남는 자리를 꽉 채우는 단추
    private func wide(_ title: String, _ action: Action) -> some View {
        Button { model.do(action) } label: { Text(title).frame(maxWidth: .infinity) }
    }

    private var footer: some View {
        HStack {
            Button { model.do(.settings) } label: { Label("설정", systemImage: "gearshape") }
            Spacer()
            Button { model.do(.coffee) } label: { Label("커피 사 주기", systemImage: "heart") }
        }
        .buttonStyle(.plain).font(.callout).foregroundStyle(.secondary)
        .padding(.horizontal, 4)
    }

    private struct Row: View {
        let symbol: String, title: String, detail: String
        @Binding var isOn: Bool

        init(_ symbol: String, _ title: String, _ detail: String, isOn: Binding<Bool>) {
            (self.symbol, self.title, self.detail) = (symbol, title, detail)
            _isOn = isOn
        }

        var body: some View {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(isOn ? .white : .secondary)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(isOn ? AnyShapeStyle(Color.coffee) : AnyShapeStyle(.quaternary)))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 13, weight: .medium))
                    Text(detail).font(.caption).foregroundStyle(.secondary).monospacedDigit().lineLimit(1)
                }
                Spacer(minLength: 0)
                Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.mini).tint(Color.coffee).accessibilityHint(detail)
            }
            .padding(10)
        }
    }

    /// 다음 알림이 가까울수록 비어 가는 잔
    private struct Glass: View {
        let left: Double

        var body: some View {
            GeometryReader { box in
                Rectangle().fill(Color.coffee).frame(height: (box.size.height - 4) * left)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .clipShape(Cup())
                    .overlay(Cup().stroke(.secondary, lineWidth: 1.5))
            }
            .accessibilityHidden(true)
        }
    }

    private struct Cup: Shape {
        func path(in box: CGRect) -> Path {
            Path { path in
                let slant = box.width * 0.14
                path.addLines([
                    CGPoint(x: box.minX, y: box.minY), CGPoint(x: box.maxX, y: box.minY),
                    CGPoint(x: box.maxX - slant, y: box.maxY), CGPoint(x: box.minX + slant, y: box.maxY),
                ])
                path.closeSubpath()
            }
        }
    }
}

private extension View {
    func card() -> some View { background(RoundedRectangle(cornerRadius: 10).fill(.quaternary.opacity(0.5))) }
}
