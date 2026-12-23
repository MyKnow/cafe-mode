import AppKit
import CoreAudio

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

    mutating func release() -> Step? {
        guard isHolding else { return nil }
        isHolding = false
        return .unmute
    }
}

/// 맥의 소리 장치를 읽고, 내장 스피커의 음소거만 바꾼다.
enum Sound {
    private static let system = AudioObjectID(kAudioObjectSystemObject)

    static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func number(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> UInt32? {
        var place = address(selector, scope), value: UInt32 = 0, size: UInt32 = 4
        return AudioObjectGetPropertyData(object, &place, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func text(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var place = address(selector), value: Unmanaged<CFString>?, size = UInt32(MemoryLayout<CFString>.size)
        guard AudioObjectGetPropertyData(object, &place, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    static var output: AudioObjectID? { number(system, kAudioHardwarePropertyDefaultOutputDevice) }

    static var devices: [AudioObjectID] {
        var place = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &place, 0, nil, &size) == noErr else { return [] }
        var list = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        return AudioObjectGetPropertyData(system, &place, 0, nil, &size, &list) == noErr ? list : []
    }

    /// 음소거할 수 있는 내장 스피커
    static var speaker: AudioObjectID? {
        devices.first {
            way(of: $0) == kAudioDeviceTransportTypeBuiltIn && source(of: $0) == 0x6973_706B && isMuted($0) != nil // ispk
        }
    }

    static func way(of device: AudioObjectID) -> UInt32? { number(device, kAudioDevicePropertyTransportType) }
    private static func source(of device: AudioObjectID) -> UInt32? { number(device, kAudioDevicePropertyDataSource, kAudioDevicePropertyScopeOutput) }
    static func name(of device: AudioObjectID) -> String? { text(device, kAudioObjectPropertyName) }

    static func isMuted(_ device: AudioObjectID) -> Bool? {
        number(device, kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput).map { $0 != 0 }
    }

    @discardableResult
    static func mute(_ device: AudioObjectID, _ muted: Bool) -> Bool {
        var place = address(kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput), value: UInt32 = muted ? 1 : 0
        return AudioObjectSetPropertyData(device, &place, 0, nil, 4, &value) == noErr
    }

    /// 블루투스나 유선 이어폰인지. 블루투스 스피커는 이어폰과 구분하지 못한다.
    static func isEarphones(_ device: AudioObjectID) -> Bool {
        switch way(of: device) {
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: true
        default: source(of: device) == 0x6864_706E // hdpn
        }
    }

    static func onChange(_ object: AudioObjectID? = nil, _ place: AudioObjectPropertyAddress, _ action: @escaping @MainActor () -> Void) {
        var place = place
        AudioObjectAddPropertyListenerBlock(object ?? system, &place, .main) { _, _ in MainActor.assumeIsolated { action() } }
    }
}

/// 이어폰을 쓰는 동안 맥북 스피커를 막아 두고, 끊기면 알린다.
@MainActor
final class SpeakerGuard {
    private let speaker: AudioObjectID
    private let isEarphones: (AudioObjectID) -> Bool
    private(set) var rules: SpeakerRules
    private(set) var panel: Notice?
    private var lastName: String?

    var isOn: Bool {
        get { UserDefaults.standard.object(forKey: "guardsSpeaker") as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: "guardsSpeaker")
            if newValue { outputChanged() } else { release() }
        }
    }

    /// 내장 스피커를 막을 수 없는 맥이면 nil이다.
    init?(isEarphones: @escaping (AudioObjectID) -> Bool = Sound.isEarphones) {
        guard let speaker = Sound.speaker else { return nil }
        self.speaker = speaker
        self.isEarphones = isEarphones
        // 앱이 갑자기 꺼졌으면 막아 둔 채로 남는다. 다음에 켤 때 이어받는다.
        rules = SpeakerRules(isHolding: UserDefaults.standard.bool(forKey: "holdsSpeaker"))
    }

    func start() {
        Sound.onChange(nil, Sound.address(kAudioHardwarePropertyDefaultOutputDevice)) { [weak self] in self?.outputChanged() }
        Sound.onChange(speaker, Sound.address(kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput)) { [weak self] in self?.muteChanged() }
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
        UserDefaults.standard.set(rules.isHolding, forKey: "holdsSpeaker")
        switch step {
        case .mute:
            Sound.mute(speaker, true)
        case .unmute:
            panel?.close()
            Sound.mute(speaker, false)
        case .hide:
            panel?.close()
        case .tell:
            panel?.close()
            panel = Notice(
                "\(lastName ?? "이어폰") 연결이 끊겼어요", "소리가 새지 않게 맥북 스피커를 막아 뒀어요. 음량 키를 눌러도 다시 켜져요.",
                symbol: "speaker.slash.fill", button: "스피커로 듣기", seconds: 60
            ) { [weak self] in self?.release() }
        case nil:
            break
        }
    }
}
