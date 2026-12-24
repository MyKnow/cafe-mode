import CoreAudio
import IOKit.audio

/// 맥의 소리 장치를 읽고, 내장 스피커의 음소거만 바꾼다.
enum Sound {
    /// 장치 하나가 아니라 맥 전체의 소리 설정
    static let system = AudioObjectID(kAudioObjectSystemObject)

    static func address(
        _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func number(
        _ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> UInt32? {
        var place = address(selector, scope), value: UInt32 = 0, size: UInt32 = 4
        return AudioObjectGetPropertyData(object, &place, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func text(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var place = address(selector), value: Unmanaged<CFString>?, size = UInt32(MemoryLayout<CFString>.size)
        guard AudioObjectGetPropertyData(object, &place, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    static var output: AudioObjectID? { number(system, kAudioHardwarePropertyDefaultOutputDevice) }

    private static var devices: [AudioObjectID] {
        var place = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &place, 0, nil, &size) == noErr else { return [] }
        var list = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        return AudioObjectGetPropertyData(system, &place, 0, nil, &size, &list) == noErr ? list : []
    }

    /// 음소거할 수 있는 내장 스피커
    static var speaker: AudioObjectID? {
        devices.first {
            way(of: $0) == kAudioDeviceTransportTypeBuiltIn && source(of: $0) == kIOAudioOutputPortSubTypeInternalSpeaker && isMuted($0) != nil
        }
    }

    /// 블루투스인지 내장인지 같은 연결 방식
    private static func way(of device: AudioObjectID) -> UInt32? { number(device, kAudioDevicePropertyTransportType) }
    /// 내장 장치에서 소리가 나가는 곳. 스피커와 이어폰 구멍을 구분한다.
    private static func source(of device: AudioObjectID) -> Int? {
        number(device, kAudioDevicePropertyDataSource, kAudioDevicePropertyScopeOutput).map(Int.init)
    }

    static func name(of device: AudioObjectID) -> String? { text(device, kAudioObjectPropertyName) }

    static func isMuted(_ device: AudioObjectID) -> Bool? {
        number(device, kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput).map { $0 != 0 }
    }

    static func mute(_ device: AudioObjectID, _ muted: Bool) {
        var place = address(kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput), value: UInt32 = muted ? 1 : 0
        AudioObjectSetPropertyData(device, &place, 0, nil, 4, &value)
    }

    /// 블루투스나 유선 이어폰인지. 블루투스 스피커는 이어폰과 구분하지 못한다.
    static func isEarphones(_ device: AudioObjectID) -> Bool {
        switch way(of: device) {
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: true
        default: source(of: device) == kIOAudioOutputPortSubTypeHeadphones
        }
    }

    /// 지금 소리가 나에게만 들리는지
    static var isPrivate: Bool { output.map(isEarphones) ?? false }

    /// 값이 바뀔 때마다 부른다.
    static func onChange(
        _ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
        _ action: @escaping @MainActor @Sendable () -> Void
    ) {
        var place = address(selector, scope)
        AudioObjectAddPropertyListenerBlock(object, &place, .main) { _, _ in MainActor.assumeIsolated { action() } }
    }
}
