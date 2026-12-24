/// 스피커를 언제 막고 언제 푸는지 정하는 규칙.
/// 끊긴 다음에 막으면 늦으므로, 이어폰을 쓰는 동안 미리 막아 둔다.
struct SpeakerRules: Equatable {
    enum Output { case earphones, speaker, other }
    enum Step: Equatable { case mute, unmute, tell, hide }

    /// 우리가 막아 둔 상태인지. 주인이 직접 꺼 둔 스피커는 막은 것으로 치지 않고, 켜지도 않는다.
    private(set) var isHolding: Bool
    private var output = Output.other

    init(isHolding: Bool = false) {
        self.isHolding = isHolding
    }

    /// 소리 나는 곳이 바뀌었거나 앱을 막 켰을 때 부른다.
    mutating func outputChanged(to new: Output, speakerMuted: Bool) -> Step? {
        defer { output = new }
        if isHolding, !speakerMuted { isHolding = false }
        switch new {
        case .earphones:
            if isHolding { return .hide }
            guard output != .earphones, !speakerMuted else { return nil }
            isHolding = true
            return .mute
        case .speaker:
            return isHolding && output != .speaker ? .tell : nil
        case .other:
            return nil
        }
    }

    /// 음량 키 등으로 주인이 스피커를 다시 켜면 우리 일은 끝난다.
    mutating func muteChanged(to muted: Bool) -> Step? {
        guard isHolding, !muted else { return nil }
        isHolding = false
        return .hide
    }

    /// 막기를 그만둔다. 이어폰을 낀 채로 껐다 켜도 다시 막도록, 이어폰을 보았던 것도 잊는다.
    mutating func release() -> Step? {
        output = .other
        guard isHolding else { return nil }
        isHolding = false
        return .unmute
    }
}
