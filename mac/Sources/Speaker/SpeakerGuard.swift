import CoreAudio

/// 이어폰을 쓰는 동안 맥북 스피커를 막아 두고, 끊기면 알린다.
@MainActor
final class SpeakerGuard {
    private let speaker: AudioObjectID
    private let isEarphones: (AudioObjectID) -> Bool
    private(set) var rules = SpeakerRules()
    private(set) var notice: Notice?
    private var lastName: String?
    /// 앱이 갑자기 꺼졌으면 막아 둔 채로 남는다. 다음에 켤 때 이어받으려고 적어 둔다.
    @Saved("holdsSpeaker") private var isHolding = false

    @Saved("guardsSpeaker") var isOn = true {
        didSet { if isOn { outputChanged() } else { release() } }
    }

    /// 내장 스피커를 막을 수 없는 맥이면 nil이다.
    init?(isEarphones: @escaping (AudioObjectID) -> Bool = Sound.isEarphones) {
        guard let speaker = Sound.speaker else { return nil }
        self.speaker = speaker
        self.isEarphones = isEarphones
        rules = SpeakerRules(isHolding: isHolding)
    }

    func start() {
        Sound.onChange(Sound.system, kAudioHardwarePropertyDefaultOutputDevice) { [weak self] in self?.outputChanged() }
        Sound.onChange(speaker, kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput) { [weak self] in self?.muteChanged() }
        outputChanged()
    }

    private func outputChanged() {
        guard isOn, let output = Sound.output else { return }
        let kind: SpeakerRules.Output = output == speaker ? .speaker : isEarphones(output) ? .earphones : .other
        if kind == .earphones { lastName = Sound.name(of: output) }
        run(rules.outputChanged(to: kind, speakerMuted: Sound.isMuted(speaker) ?? false))
    }

    private func muteChanged() {
        run(rules.muteChanged(to: Sound.isMuted(speaker) ?? false))
    }

    /// 패널에 보여 줄 지금 상태
    var state: PanelState.Speaker {
        !rules.isHolding ? .waiting : Sound.output == speaker ? .dropped : .guarding
    }

    /// 막아 둔 것을 푼다. 주인이 직접 꺼 둔 스피커는 건드리지 않는다.
    func release() { run(rules.release()) }

    private func run(_ step: SpeakerRules.Step?) {
        isHolding = rules.isHolding
        switch step {
        case .mute:
            Sound.mute(speaker, true)
        case .unmute:
            notice?.close()
            Sound.mute(speaker, false)
        case .hide:
            notice?.close()
        case .tell:
            notice?.close()
            notice = Notice(
                "\(lastName ?? "이어폰") 연결이 끊겼어요", "소리가 새지 않게 맥북 스피커를 막아 뒀어요. 음량 키를 눌러도 다시 켜져요.",
                symbol: "speaker.slash.fill", button: "스피커로 듣기", seconds: 60
            ) { [weak self] in self?.release() }
        case nil:
            break
        }
    }
}
