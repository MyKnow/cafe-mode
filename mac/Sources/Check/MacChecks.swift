#if DEBUG
import AppKit
import AVFoundation
import CoreAudio
import ServiceManagement

/// 팬, 스피커, 전기, 자동 실행처럼 맥과 이어진 기능을 진짜로 돌려 본다. 바꾼 것은 끝나기 전에 되돌린다.
extension SelfCheck {
    /// 팬이 시끄러워진 것처럼 꾸미고, 이 점검이 켠 프로그램을 조용히 시켰다가 되돌린다.
    static func fan(_: AppDelegate) async {
        let real = FanWatch(isAway: { false })
        check("reads the fans", real != nil, real?.summary ?? "no fans")
        let busy = Process()
        busy.executableURL = URL(fileURLWithPath: "/usr/bin/yes")
        busy.standardOutput = FileHandle.nullDevice
        try? busy.run()
        defer { busy.terminate() }
        let pid = busy.processIdentifier
        func priority() -> Int32 {
            var info = proc_taskinfo()
            proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, Int32(MemoryLayout<proc_taskinfo>.size))
            return info.pti_priority
        }
        var isAway = true
        let list = "\(pid) \(getuid()) 312.0 /usr/bin/yes"
        let fans = FanWatch(read: { [Fan(now: 6000, slowest: 2317, fastest: 7826)] }, isAway: { isAway }, list: { list })
        for second in stride(from: 0.0, to: 30, by: 3) { fans.look(at: second) }
        await pause(0.3)
        check("silent while away", fans.notice == nil)
        isAway = false
        let front = NSWorkspace.shared.frontmostApplication
        for second in stride(from: 30.0, to: 60, by: 3) { fans.look(at: second) }
        await pause(0.8)
        check("tells when it stays loud", fans.notice?.window.isVisible == true)
        check("does not take the focus", NSWorkspace.shared.frontmostApplication == front)
        save(fans.notice?.window, "fan-1.png")
        let before = priority()
        fans.notice?.pressed()
        await pause(0.8)
        let calm = priority()
        check("calms the program", calm < before && fans.calmed != nil, "priority \(before) -> \(calm)")
        save(fans.notice?.window, "fan-2.png")
        fans.notice?.pressed()
        await pause(0.5)
        check("puts it back", priority() == before && fans.calmed == nil, "priority \(priority())")
        let key = "fanRaised", old = UserDefaults.standard.object(forKey: key)
        await fans.tell(heard: 0.67)
        await pause(0.8)
        save(fans.notice?.window, "fan-3.png")
        fans.notice?.pressedOther()
        check("fine for now raises the limit", (fans.raisedLimit ?? 0) > 0.7, fans.raisedLimit ?? 0)
        await pause(0.8)
        save(fans.notice?.window, "fan-4.png")
        fans.notice?.close()
        UserDefaults.standard.set(old, forKey: key)
        check("the program was not stopped", busy.isRunning)
        note("sound goes to earphones now: \(Sound.isPrivate)")
    }

    /// 임시 출력 장치를 만들어 이어폰으로 치고 실제로 소리 나는 곳을 잠깐 바꿔 본다. 끝나면 처음 상태로 되돌린다.
    static func speaker(_: AppDelegate) async {
        guard let speaker = Sound.speaker, let first = Sound.output, let muted = Sound.isMuted(speaker) else { return check("has a speaker", false) }
        let recipe: [String: Any] = [
            kAudioAggregateDeviceNameKey: "점검용 이어폰", kAudioAggregateDeviceUIDKey: "local.cafe-mode.check",
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: "BuiltInSpeakerDevice"]],
        ]
        var stand = AudioObjectID(0)
        guard first == speaker, AudioHardwareCreateAggregateDevice(recipe as CFDictionary, &stand) == noErr else {
            return check("can be tried here", false, "the speaker must be the output")
        }
        defer { AudioHardwareDestroyAggregateDevice(stand) }
        await pause(0.5)
        func play(_ device: AudioObjectID) {
            var place = Sound.address(kAudioHardwarePropertyDefaultOutputDevice), id = device
            AudioObjectSetPropertyData(Sound.system, &place, 0, nil, 4, &id)
        }
        let keys = ["holdsSpeaker", "guardsSpeaker"], old = keys.map { UserDefaults.standard.object(forKey: $0) }
        UserDefaults.standard.set(false, forKey: "holdsSpeaker")
        UserDefaults.standard.set(true, forKey: "guardsSpeaker")
        Sound.mute(speaker, false)
        await pause(0.2)
        let guarded = SpeakerGuard(isEarphones: { $0 == stand })
        guarded?.start()
        check("leaves the speaker alone at first", Sound.isMuted(speaker) == false)
        play(stand)
        await pause(0.4)
        check("mutes the speaker while earphones are used", Sound.isMuted(speaker) == true && Sound.output == stand)
        play(speaker)
        await pause(0.5)
        check("the speaker is still muted after the drop", Sound.isMuted(speaker) == true && Sound.output == speaker)
        check("tells about it", guarded?.notice?.window.isVisible == true)
        save(guarded?.notice?.window, "speaker.png")
        play(stand)
        await pause(0.4)
        check("the notice goes away when they come back", guarded?.notice?.window.isVisible == false && Sound.isMuted(speaker) == true)
        play(speaker)
        await pause(0.4)
        guarded?.notice?.pressed()
        await pause(0.3)
        check("the button turns the speaker on", Sound.isMuted(speaker) == false && guarded?.rules.isHolding == false)
        play(stand)
        await pause(0.3)
        play(speaker)
        await pause(0.3)
        Sound.mute(speaker, false)
        await pause(0.3)
        check("turning it on by hand ends it", guarded?.notice?.window.isVisible == false && guarded?.rules.isHolding == false)
        play(stand)
        await pause(0.3)
        guarded?.release()
        await pause(0.2)
        check("quitting turns the speaker back on", Sound.isMuted(speaker) == false)
        play(first)
        Sound.mute(speaker, muted)
        await pause(0.3)
        for (key, value) in zip(keys, old) { UserDefaults.standard.set(value, forKey: key) }
        check("everything is as before", Sound.output == first && Sound.isMuted(speaker) == muted, "muted: \(muted)")
    }

    /// 세 시간 앉아 있었던 것처럼 꾸며 알림과 영수증을 찍는다.
    static func receipt(_: AppDelegate) async {
        let store = UserDefaults(suiteName: "local.cafe-mode.check")!
        defer { store.removePersistentDomain(forName: "local.cafe-mode.check") }
        check("reads the wall meter", WallMeter.read() != nil, WallMeter.read().map { String(format: "%.1f Wh", $0) } ?? "")
        var used = 100.0, isAway = true
        let tab = CafeTab(store: store, meter: { used }, isAway: { isAway }), start = Date.now.addingTimeInterval(-3 * 3600)
        tab.order(at: start)
        for minute in 1...125 { used += 0.9; tab.look(at: start.addingTimeInterval(Double(minute) * 60)) }
        check("silent while away", tab.notice == nil)
        isAway = false
        tab.look(at: start.addingTimeInterval(126 * 60))
        await pause(0.5)
        check("reminds after coming back", tab.notice?.window.isVisible == true)
        save(tab.notice?.window, "drink.png")
        tab.order(at: start.addingTimeInterval(130 * 60))
        for minute in 131...180 { used += 0.9; tab.look(at: start.addingTimeInterval(Double(minute) * 60)) }
        check("two drinks", tab.visit?.drinks.count == 2, tab.visit?.won.map(Words.won) ?? "")
        tab.showReceipt()
        await pause(0.8)
        save(tab.window, "receipt.png")
        let shared = tab.visit.flatMap { Receipt(visit: $0, now: .now).picture }
        check("picture to share", shared.map { $0.size.width > 200 } == true)
        save(shared?.cgImage(forProposedRect: nil, context: nil, hints: nil), "receipt-shared.png")
        tab.leave()
        check("leaving clears it", tab.visit == nil && tab.window == nil)
    }

    /// 로그인 항목에 넣었다가 바로 뺀다. 이미 들어 있으면 건드리지 않는다.
    /// macOS는 번들 아이디마다 먼저 등록한 앱 하나만 받아 준다. 그래서 이 점검을 하고 나면 macOS가 그 기록을
    /// 치울 때까지(하루에 한 번) 설치해 둔 앱에서는 자동 실행을 켤 수 없다.
    static func login(_ app: AppDelegate) async {
        let service = SMAppService.mainApp
        guard service.status != .enabled else { return check("not tried, already on", true) }
        let first = service.status
        app.act(.login(true))
        await pause(0.5)
        check("turns on", service.status == .enabled, "\(first.rawValue) -> \(service.status.rawValue)")
        app.act(.login(false))
        await pause(0.5)
        check("turns off", service.status != .enabled, "\(service.status.rawValue)")
    }

    /// 카메라 허락 상태만 읽는다. 묻는 창은 띄우지 않는다.
    static func access(_: AppDelegate) async {
        let names: [AVAuthorizationStatus: String] = [.notDetermined: "will ask", .authorized: "allowed", .denied: "denied", .restricted: "restricted"]
        note("camera: \(names[AVCaptureDevice.authorizationStatus(for: .video)] ?? "?")")
        note("camera effects: gestures \(AVCaptureDevice.reactionEffectGesturesEnabled), portrait \(AVCaptureDevice.isPortraitEffectEnabled), studio light \(AVCaptureDevice.isStudioLightEnabled)")
        note("face comparison: \(FaceReader.version.map { String($0, radix: 16) } ?? "not usable")")
    }
}
#endif
