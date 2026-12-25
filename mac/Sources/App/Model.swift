import Foundation

/// 패널, 설정 창, 안내에서 시킬 수 있는 일
enum Action {
    case away, message(String), buddy(BuddyChoice), preview
    case enroll, eraseFace
    case fan(Bool), fanLevel(FanLevel), resetFan, tryFan, restore
    case speaker(Bool), listen
    case drink, reminder(Double), receipt
    case settings, guide, login(Bool), home, coffee, quit
}

/// 창에 보여 줄 지금 상태를 들고 있다. 창에서 무엇을 누르면 그 일을 시키고 상태를 다시 읽는다.
@MainActor
final class Model<State: Equatable>: ObservableObject {
    @Published private(set) var state: State
    private let read: () -> State
    private let act: (Action) -> Void

    init(read: @escaping () -> State, act: @escaping (Action) -> Void) {
        self.read = read
        self.act = act
        state = read()
    }

    func `do`(_ action: Action) {
        act(action)
        refresh()
    }

    func refresh() {
        let new = read()
        if new != state { state = new }
    }
}
