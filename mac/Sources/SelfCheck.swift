#if DEBUG
import AppKit
import AVFoundation
import CoreAudio
import ServiceManagement
import SwiftUI

/// 개발용 빌드에만 들어가는 자체 점검. 카메라를 켜지 않고, 맥을 잠그기 전에 끝난다.
/// 사용법: open CafeMode.app --args --selfcheck window|main|enroll|fan|speaker|receipt|login|panel|settings|guide|notice|full|trial|face|power|access 결과폴더 [--corner]
/// --corner를 붙이면 화면 전체 대신 오른쪽 아래 작은 자리만 덮는다.
@MainActor
enum SelfCheck {
    private static var lines: [String] = []

    static func run(_ away: Away, icon: NSView?, openWindow: @escaping () -> NSWindow?) -> Bool {
        let arguments = CommandLine.arguments
        guard let at = arguments.firstIndex(of: "--selfcheck"), arguments.count > at + 2 else { return false }
        let kind = arguments[at + 1]
        let folder = URL(fileURLWithPath: arguments[at + 2])
        if arguments.contains("--corner"), let screen = NSScreen.main?.visibleFrame {
            Cover.places = { [NSRect(x: screen.maxX - 756, y: screen.minY, width: 756, height: 491)] }
        }
        Task {
            switch kind {
            case "full": await full(away, folder)
            case "trial": await trial(away, folder)
            case "face": await face(folder)
            case "fan": await fan(folder)
            case "login": await login()
            case "panel": await panel(folder)
            case "settings": await settings(folder)
            case "guide": await guide(folder)
            case "buddies": await buddies(folder)
            case "notice": await notice(folder)
            case "receipt": await receipt(folder)
            case "speaker": await speaker(folder)
            case "enroll": await enroll(folder)
            case "power": await power()
            case "access": access()
            case "main": await main(icon, openWindow, folder)
            default: await window(folder)
            }
            try? lines.joined(separator: "\n").write(to: folder.appending(path: "\(kind).txt"), atomically: true, encoding: .utf8)
            exit(0)
        }
        return true
    }

    private static func check(_ name: String, _ ok: Bool, _ detail: Any = "") {
        lines.append("\(ok ? "ok  " : "FAIL") \(name) \(detail)")
    }

    /// 카메라 허락 상태만 읽는다. 묻는 창은 띄우지 않는다.
    private static func access() {
        let names: [AVAuthorizationStatus: String] = [.notDetermined: "will ask", .authorized: "allowed", .denied: "denied", .restricted: "restricted"]
        lines.append("camera: \(names[AVCaptureDevice.authorizationStatus(for: .video)] ?? "?")")
        lines.append("camera effects: gestures \(AVCaptureDevice.reactionEffectGesturesEnabled), portrait \(AVCaptureDevice.isPortraitEffectEnabled), studio light \(AVCaptureDevice.isStudioLightEnabled)")
        lines.append("face comparison: \(FaceReader.version.map { String($0, radix: 16) } ?? "not usable")")
    }

    private static func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    private static func main(_ icon: NSView?, _ open: () -> NSWindow?, _ folder: URL) async {
        guard let window = open() else { return check("main window", false) }
        await pause(1.5)
        save(window, folder.appending(path: "main.png"))
        let titles = (NSApp.delegate as? AppDelegate)?.menu.items.map(\.title) ?? []
        check("menu has everything", titles.contains("설정…") && titles.contains("카페 모드 끝내기"), titles)
        // 노치 뒤에 숨으면 자리는 있어도 보이지 않는다고 나온다.
        let bar = icon?.window
        check("icon is in the menu bar", bar?.occlusionState.contains(.visible) == true, bar.map { "\($0.frame)" } ?? "no place")
    }

    /// 화면을 덮지 않고 작은 창에 띄워 모양만 찍는다.
    private static func window(_ folder: URL) async {
        let screen = NSScreen.main!.visibleFrame
        let frame = NSRect(x: screen.maxX - 1008, y: screen.minY, width: 1008, height: 655)
        let fingerprint = Fingerprint()
        let window = CoverWindow(frame: frame, message: "화장실 다녀올게요", fingerprint: fingerprint?.view)
        window.offerFace(note: nil)
        window.orderFrontRegardless()
        Task { _ = await fingerprint?.waitForOwner(onStranger: {}) }
        await pause(1.5)
        window.screenView.tell("setWatching", true)
        for step in 0..<12 {
            window.screenView.tell("setPeople", [["x": 0.5 + Double(step) * 0.035, "y": 0.4, "size": 0.14]])
            await pause(0.12)
        }
        save(window, folder.appending(path: "1-passer-by.png"))
        window.screenView.tell("touched", 15)
        window.emphasizeUnlock()
        await pause(0.9)
        save(window, folder.appending(path: "2-touched.png"))
        window.screenView.tell("welcome")
        await pause(0.6)
        save(window, folder.appending(path: "3-welcome.png"))
        let text = try? await window.screenView.evaluateJavaScript("document.getElementById('message').textContent") as? String
        check("page follows the app", text == "어서 오세요!", text ?? "no answer")
    }

    /// 다른 앱을 쓰는 동안 알림의 두 단추가 첫 클릭에 듣는지 보고, 모든 알림의 모양을 찍는다. 진짜 마우스는 움직이지 않는다.
    private static func notice(_ folder: URL) async {
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        func click(_ window: NSWindow, _ x: CGFloat) {
            for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = NSEvent.mouseEvent(with: kind, location: NSPoint(x: x, y: window.frame.height / 2), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
                if let event { NSApp.sendEvent(event) }
            }
        }
        for (name, x) in [("close", 22.0), ("action", 80.0)] {
            var pressed = false
            let notice = Notice("점검", "단추를 눌러 봅니다.", symbol: "fan.fill", button: "조용히 시키기") { pressed = true }
            await pause(0.5)
            click(notice.window, notice.window.frame.width - x)
            await pause(0.5)
            check("\(name) button works at the first click", !notice.window.isVisible && pressed == (name == "action"), "pressed \(pressed)")
        }
        let brief = Notice("점검", "곧 사라집니다.", symbol: "fan.fill", button: nil, seconds: 1, action: nil)
        await pause(1.8)
        check("goes away by itself", !brief.window.isVisible)
        check("does not take the focus", NSWorkspace.shared.frontmostApplication?.processIdentifier == front)

        for look in [NSAppearance.Name.aqua, .darkAqua] {
            let view = VStack(spacing: 14) {
                NoticeView(title: "팬 소리가 커졌어요", detail: "Google Chrome에서 CPU를 많이 쓰고 있어요 (312%).", symbol: "fan.fill", button: "조용히 시키기")
                NoticeView(title: "팬 소리가 커졌어요", detail: "CPU를 많이 쓰는 프로그램은 없어요. 그래픽 작업 중이거나 바람구멍이 막혔을 수 있어요.", symbol: "fan.fill", button: nil)
                NoticeView(title: "에어팟 프로 연결이 끊겼어요", detail: "소리가 새지 않게 맥북 스피커를 막아 뒀어요. 음량 키를 눌러도 다시 켜져요.", symbol: "speaker.slash.fill", button: "스피커로 듣기")
                NoticeView(title: "음료 시킨 지 2시간 됐어요", detail: "더 있을 거라면 한 잔 더 어때요?", symbol: "cup.and.saucer.fill", button: "주문했어요")
                HintView(text: "자리를 뜨면 화면을 덮을게요. 맥을 다시 쓰면 취소돼요.")
            }.padding(20).background(Color(nsColor: .underPageBackgroundColor))
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.appearance = NSAppearance(named: look)
            window.makeKeyAndOrderFront(nil)
            await pause(0.8)
            save(window, folder.appending(path: "notice-\(look == .aqua ? "light" : "dark").png"))
            window.orderOut(nil)
        }
    }

    /// 안내를 끝내면 패널이 열리는지 보고, 단계마다 모양을 찍는다.
    private static func guide(_ folder: URL) async {
        guard let app = NSApp.delegate as? AppDelegate else { return check("app", false) }
        await pause(1.5)
        app.showGuide()
        await pause(0.5)
        check("opens", app.guideWindow?.isKeyWindow == true)
        app.endGuide()
        await pause(1)
        check("ends at the panel", app.guideWindow == nil && app.popover.isShown)
        app.togglePanel()
        await pause(1)

        for (name, step, hasFace) in [("1", Guide.Step.eyes, false), ("2", .face, false), ("2-done", .face, true), ("3", .icon, true)] {
            let model = SettingsModel(read: { SettingsState(hasFace: hasFace) }, act: { _ in })
            let window = GuideWindow(model: model, message: Message.standard, step: step, onTry: {}, onDone: {})
            window.makeKeyAndOrderFront(nil)
            await pause(1.8)
            save(window, folder.appending(path: "guide-\(name).png"))
            window.orderOut(nil)
        }
    }

    /// 화면 쪽 얼굴을 모두 그려서 설정에 쓸 목록과 작은 그림을 folder/characters에 만들고, 앱에 든 것과 같은지 본다.
    private static func buddies(_ folder: URL) async {
        let screen = ScreenView(message: "점검 중"), out = folder.appending(path: "characters")
        await pause(1.5)
        guard let list = try? await screen.evaluateJavaScript("JSON.stringify(CupFace.families, null, 1)") as? String,
              let families = try? JSONDecoder().decode([Buddy.Family].self, from: Data(list.utf8)) else { return check("list", false) }
        try? FileManager.default.removeItem(at: out)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        check("list written", (try? list.write(to: out.appending(path: "list.json"), atomically: true, encoding: .utf8)) != nil, families.map { "\($0.id) \($0.items.count)" })
        check("same list in the app", families == Buddy.families)
        var size = 0, missing: [String] = [], drawn: Set<Data> = []
        for family in families {
            try? FileManager.default.createDirectory(at: out.appending(path: family.id), withIntermediateDirectories: true)
            for buddy in family.items {
                let draw = "(() => { const c = document.createElement('canvas'), f = new CupFace(c); f.wear('\(buddy.id)'); f.resize(36, 2); f.draw(CupFace.moods.calm, 1, [{ x: 0, y: 0 }, { x: 0, y: 0 }]); return c.toDataURL().split(',')[1]; })()"
                let png = (try? await screen.evaluateJavaScript(draw) as? String).flatMap { Data(base64Encoded: $0) } ?? Data()
                try? png.write(to: out.appending(path: "\(buddy.id).png"))
                size += png.count
                drawn.insert(png)
                if Buddy.picture(buddy.id) == nil { missing.append(buddy.id) }
            }
        }
        check("every picture is different", drawn.count == families.flatMap(\.items).count, "\(drawn.count) pictures, \(size / 1024) KB")
        check("every picture is in the app", missing.isEmpty, missing.count)
    }

    /// 진짜 설정은 바꾸지 않고 창과 단축키만 보고, 꾸며 낸 값으로 모양을 찍는다.
    private static func settings(_ folder: URL) async {
        guard let app = NSApp.delegate as? AppDelegate else { return check("app", false) }
        check("no shortcuts at first", NSApp.mainMenu == nil)
        app.showSettings()
        await pause(1)
        guard let window = app.settingsWindow else { return check("window", false) }
        check("opens", window.isVisible && window.isKeyWindow, "\(window.frame)")
        check("fits the screen", window.screen?.visibleFrame.contains(window.frame) == true)
        check("shortcuts work here", NSApp.mainMenu?.items.count == 3)
        let quit = NSApp.mainMenu?.items.flatMap { $0.submenu?.items ?? [] }.contains { $0.keyEquivalent == "q" }
        check("no quit shortcut", quit == false)
        check("nothing is being edited", !(window.firstResponder is NSText))
        save(window, folder.appending(path: "settings-real.png"))
        let other = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
        other.isReleasedWhenClosed = false
        other.makeKeyAndOrderFront(nil)
        await pause(0.3)
        check("shortcuts gone in other windows", NSApp.mainMenu == nil)
        other.orderOut(nil)
        window.makeKeyAndOrderFront(nil)
        await pause(0.3)
        NSApp.mainMenu?.items.last?.submenu?.performActionForItem(at: 0)
        await pause(0.5)
        check("closes by shortcut", !window.isVisible)

        var sample = SettingsState(message: "화장실 다녀올게요", buddy: BuddyChoice(id: "dot/cat"), hasFace: true, hasFaceFile: true, fan: .normal, fanNow: "지금 2,502rpm, 조용한 편", guardsSpeaker: true, opensAtLogin: true)
        let model = SettingsModel(read: { sample }, act: { 
            if case .message(let text) = $0 { sample.message = Message.clean(text) }
            if case .buddy(let buddy) = $0 { sample.buddy = buddy }
        })
        for look in [NSAppearance.Name.aqua, .darkAqua] {
            let window = SettingsWindow(model: model)
            window.appearance = NSAppearance(named: look)
            window.makeKeyAndOrderFront(nil)
            await pause(0.8)
            save(window, folder.appending(path: "settings-\(look == .aqua ? "light" : "dark").png"))
            window.orderOut(nil)
        }
    }

    /// 진짜 패널을 열었다 닫고, 꾸며 낸 상태들을 밝은 화면과 어두운 화면으로 찍는다.
    private static func panel(_ folder: URL) async {
        guard let app = NSApp.delegate as? AppDelegate else { return check("app", false) }
        // 앱을 켠 직후에는 아이콘이 아직 자리를 잡지 못했다.
        await pause(1.5)
        lines.append("icon: \(app.item?.button?.window.map { "\($0.frame), visible \($0.occlusionState.contains(.visible))" } ?? "no window")")
        let before = NSWorkspace.shared.frontmostApplication, wasActive = NSApp.isActive
        app.togglePanel()
        await pause(0.8)
        let window = app.popover.contentViewController?.view.window
        check("opens under the icon", app.popover.isShown && window != nil, window.map { "\($0.frame)" } ?? "")
        if let window {
            check("takes keys", window.isKeyWindow)
            check("fits the screen", window.screen?.frame.contains(window.frame) == true)
            save(window, folder.appending(path: "panel-real.png"))
        }
        app.togglePanel()
        await pause(1.5)
        check("closes again", !app.popover.isShown)
        check("gives the focus back", NSWorkspace.shared.frontmostApplication == before, "\(before?.localizedName ?? "-") -> \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "-"), active at first \(wasActive), windows \(NSApp.windows.filter { $0.isVisible && $0.styleMask.contains(.titled) }.map { "\(type(of: $0)) \($0.title)" })")
        // 메뉴가 열려 있는 동안에는 코드가 멈추므로, 열리면 바로 닫히게 해 둔다.
        var opened = 0
        let watch = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: app.menu, queue: nil) { note in
            opened += 1
            let menu = note.object as? NSMenu
            RunLoop.main.perform(inModes: [.common, .eventTracking]) { menu?.cancelTracking() }
        }
        app.showMenu()
        check("right click opens the menu", opened == 1 && app.item?.menu == nil, opened)
        await pause(0.5)
        app.togglePanel()
        await pause(0.5)
        app.act(.settings)
        await pause(1.5)
        check("settings opens its window", app.settingsWindow?.isKeyWindow == true && !app.popover.isShown)
        NotificationCenter.default.removeObserver(watch)

        let states = [
            PanelState(fan: "지금 팬이 멈춰 있어요", speaker: .waiting),
            PanelState(hasFace: true, fan: "지금 2,502rpm, 조용한 편", speaker: .guarding, drink: .init(count: 2, since: 50 * 60, stay: 3 * 3600, won: 23.6, left: 0.58)),
            PanelState(hasFace: true, fan: "지금 6,120rpm, 시끄러운 편", fanIsOn: false, calmed: "Google Chrome", speaker: .dropped, drink: .init(count: 1, since: 7000, stay: 7000, won: 0.4, left: 0.03)),
        ]
        for look in [NSAppearance.Name.aqua, .darkAqua] {
            let view = HStack(alignment: .top, spacing: 16) {
                ForEach(states.indices, id: \.self) { n in Panel(model: PanelModel(read: { states[n] }, act: { _ in })).background(Color(nsColor: .windowBackgroundColor)) }
            }.padding(16).background(.gray)
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.appearance = NSAppearance(named: look)
            window.makeKeyAndOrderFront(nil)
            await pause(0.8)
            save(window, folder.appending(path: "panel-\(look == .aqua ? "light" : "dark").png"))
            window.orderOut(nil)
        }
    }

    /// 로그인 항목에 넣었다가 바로 뺀다. 이미 들어 있으면 건드리지 않는다.
    private static func login() async {
        let service = SMAppService.mainApp
        guard service.status != .enabled else { return check("not tried, already on", true) }
        let first = service.status
        func press(_ isOn: Bool) { (NSApp.delegate as? AppDelegate)?.change(.login(isOn)) }
        press(true)
        await pause(0.5)
        check("turns on", service.status == .enabled, "\(first.rawValue) -> \(service.status.rawValue)")
        press(false)
        await pause(0.5)
        check("turns off", service.status != .enabled, "\(service.status.rawValue)")
    }

    /// 세 시간 앉아 있었던 것처럼 꾸며 알림과 영수증을 찍는다.
    private static func receipt(_ folder: URL) async {
        let store = UserDefaults(suiteName: "local.cafe-mode.check")!
        defer { store.removePersistentDomain(forName: "local.cafe-mode.check") }
        check("reads the wall meter", WallMeter.read() != nil, WallMeter.read().map { String(format: "%.1f Wh", $0) } ?? "")
        var used = 100.0, isAway = true
        let tab = CafeTab(store: store, meter: { used }, isAway: { isAway }), start = Date.now.addingTimeInterval(-3 * 3600)
        tab.order(at: start)
        for minute in 1...125 { used += 0.9; tab.look(at: start.addingTimeInterval(Double(minute) * 60)) }
        check("silent while away", tab.panel == nil)
        isAway = false
        tab.look(at: start.addingTimeInterval(126 * 60))
        await pause(0.5)
        check("reminds after coming back", tab.panel?.window.isVisible == true)
        if let window = tab.panel?.window { save(window, folder.appending(path: "drink.png")) }
        tab.order(at: start.addingTimeInterval(130 * 60))
        for minute in 131...180 { used += 0.9; tab.look(at: start.addingTimeInterval(Double(minute) * 60)) }
        check("two drinks", tab.visit?.drinks.count == 2, tab.summary())
        tab.showReceipt()
        await pause(0.8)
        if let window = tab.window { save(window, folder.appending(path: "receipt.png")) }
        if let shared = tab.visit.flatMap({ CafeTab.picture(of: Receipt(visit: $0, now: .now)) })?.tiffRepresentation.flatMap(NSBitmapImageRep.init) {
            try? shared.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "receipt-shared.png"))
        }
        check("picture to share", tab.visit.flatMap { CafeTab.picture(of: Receipt(visit: $0, now: .now)) }.map { $0.size.width > 200 } == true)
        tab.leave()
        check("leaving clears it", tab.visit == nil && tab.window == nil)
    }

    /// 임시 출력 장치를 만들어 이어폰으로 치고 실제로 소리 나는 곳을 잠깐 바꿔 본다. 끝나면 처음 상태로 되돌린다.
    private static func speaker(_ folder: URL) async {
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
            AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &place, 0, nil, 4, &id)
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
        check("tells about it", guarded?.panel?.window.isVisible == true)
        if let window = guarded?.panel?.window { save(window, folder.appending(path: "speaker.png")) }
        play(stand)
        await pause(0.4)
        check("the notice goes away when they come back", guarded?.panel?.window.isVisible == false && Sound.isMuted(speaker) == true)
        play(speaker)
        await pause(0.4)
        guarded?.panel?.pressed()
        await pause(0.3)
        check("the button turns the speaker on", Sound.isMuted(speaker) == false && guarded?.rules.isHolding == false)
        play(stand)
        await pause(0.3)
        play(speaker)
        await pause(0.3)
        Sound.mute(speaker, false)
        await pause(0.3)
        check("turning it on by hand ends it", guarded?.panel?.window.isVisible == false && guarded?.rules.isHolding == false)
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

    /// 팬이 시끄러워진 것처럼 꾸미고, 이 점검이 켠 프로그램을 조용히 시켰다가 되돌린다.
    private static func fan(_ folder: URL) async {
        let real = FanWatch(isAway: { false })
        check("reads the fans", real != nil, real?.summary ?? "no fans")
        let busy = Process()
        busy.executableURL = URL(fileURLWithPath: "/usr/bin/yes")
        busy.standardOutput = FileHandle.nullDevice
        try? busy.run()
        defer { busy.terminate() }
        let pid = busy.processIdentifier
        func priority() -> Int32 { var info = proc_taskinfo(); proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, Int32(MemoryLayout<proc_taskinfo>.size)); return info.pti_priority }
        var isAway = true
        let list = "\(pid) \(getuid()) 312.0 /usr/bin/yes"
        let fans = FanWatch(read: { [Fan(now: 6000, slowest: 2317, fastest: 7826)] }, isAway: { isAway }, list: { list })
        for second in stride(from: 0.0, to: 30, by: 3) { fans.look(at: second) }
        await pause(0.3)
        check("silent while away", fans.panel == nil)
        isAway = false
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        for second in stride(from: 30.0, to: 60, by: 3) { fans.look(at: second) }
        await pause(0.8)
        check("tells when it stays loud", fans.panel?.window.isVisible == true)
        check("does not take the focus", NSWorkspace.shared.frontmostApplication?.processIdentifier == front)
        if let window = fans.panel?.window { save(window, folder.appending(path: "fan-1.png")) }
        let before = priority()
        fans.panel?.pressed()
        await pause(0.8)
        let calm = priority()
        check("calms the program", calm < before && fans.calmed != nil, "priority \(before) -> \(calm)")
        if let window = fans.panel?.window { save(window, folder.appending(path: "fan-2.png")) }
        fans.panel?.pressed()
        await pause(0.5)
        check("puts it back", priority() == before && fans.calmed == nil, "priority \(priority())")
        check("the program was not stopped", busy.isRunning)
        lines.append("sound goes to earphones now: \(FanWatch.isPrivateListening)")
    }

    /// 실제로 모든 모니터를 5초쯤 덮고, 덮는 동안과 걷힌 뒤의 상태를 적는다.
    private static func full(_ away: Away, _ folder: URL) async {
        let before = NSWorkspace.shared.frontmostApplication?.processIdentifier
        await away.start(.real, message: "점검 중이에요. 곧 걷혀요", camera: false)
        await pause(1)
        let me = Int(ProcessInfo.processInfo.processIdentifier)
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        let mine = list.filter { $0[kCGWindowOwnerPID as String] as? Int == me }
        let top = list.first { ($0[kCGWindowAlpha as String] as? Double ?? 0) > 0 }
        check("covers every place", away.cover?.windows.map(\.frame) == Cover.places(), "places: \(Cover.places()), displays: \(NSScreen.screens.count)")
        check("nothing is above it", top?[kCGWindowOwnerPID as String] as? Int == me, "front window: \(top?[kCGWindowOwnerName as String] ?? "?") at level \(top?[kCGWindowLayer as String] ?? "?") (cover: \(CGShieldingWindowLevel())), windows below: \(list.count - mine.count)")
        check("takes the keyboard", NSApp.isActive && NSApp.keyWindow is CoverWindow)
        check("app switching and force quit are off", NSApp.currentSystemPresentationOptions.isSuperset(of: [.disableProcessSwitching, .disableForceQuit]))

        let page = away.cover?.windows.first?.screenView
        _ = try? await page?.evaluateJavaScript("addEventListener('keydown', () => { window.leaked = true }); 0")
        press()
        await pause(0.2)
        check("hand leaving is not a touch", away.rules?.lockAt == nil)
        await pause(2.2)
        press()
        await pause(0.4)
        check("a later key press starts the countdown", away.rules?.lockAt != nil)
        let text = try? await page?.evaluateJavaScript("document.getElementById('status').textContent") as? String
        check("the screen says so", text?.hasSuffix("초 뒤에 잠겨요") == true, text ?? "no answer")
        if let window = away.cover?.windows.first { save(window, folder.appending(path: "full.png")) }
        let leaked = try? await page?.evaluateJavaScript("window.leaked === true") as? Bool
        check("key presses are swallowed", leaked == false)

        away.finish()
        await pause(1.6)
        check("everything is put back", !away.isOn && NSApp.presentationOptions.isEmpty && NSApp.activationPolicy() == .accessory
            && !NSApp.windows.contains { $0 is CoverWindow && $0.isVisible })
        check("the app used before is in front again", NSWorkspace.shared.frontmostApplication?.processIdentifier == before)
        check("the Mac was not locked", !LockScreen.isShowing)
    }

    /// 시험 모드가 esc 한 번에 걷히고, 만져도 잠그지 않는지 본다.
    private static func trial(_ away: Away, _ folder: URL) async {
        await away.start(.trial, message: "점검 중이에요. 곧 걷혀요", camera: false)
        await pause(AwayRules.settling + 0.2)
        press()
        await pause(0.5)
        check("a touch never starts the countdown", away.rules?.lockAt == nil)
        if let window = away.cover?.windows.first { save(window, folder.appending(path: "trial.png")) }
        press("\u{1b}", 53)
        await pause(1.6)
        check("esc lifts it", !away.isOn && NSApp.presentationOptions.isEmpty)
    }

    private static func someone(_ numbers: [Float], turn: Double = 0, nod: Double = 0) -> Look {
        Look(
            people: [Person(x: 0.5, y: 0.45, size: 0.4)],
            faces: [NearFace(print: FacePrint(numbers: numbers, version: 1), turn: turn, nod: nod, width: 0.2)]
        )
    }

    /// 카메라가 본 것처럼 알려 준다. 가까운 얼굴이 있으면 1초에 서른 번, 없으면 여덟 번이다. 화면이 걷히면 true를 돌려준다.
    private static func show(_ look: Look, to away: Away, for seconds: Double, _ folder: URL) async -> Bool {
        let gap = look.faces.isEmpty ? 0.125 : 1 / 30.0
        for _ in 0..<Int(seconds / gap) {
            if away.rules?.lockAt != nil || Away.secondsSinceUse() < 1 {
                // 점검하는 동안 누가 맥을 쓰려고 했다. 잠그지 않고 바로 비켜 준다.
                check("stopped because somebody touched the Mac", false)
                away.finish()
                await pause(1.6)
                try? lines.joined(separator: "\n").write(to: folder.appending(path: "face.txt"), atomically: true, encoding: .utf8)
                exit(0)
            }
            away.saw(look)
            if away.cover == nil { return true }
            await pause(gap)
        }
        return false
    }

    /// 실제로 모든 모니터를 20초쯤 덮는다. 카메라 대신 꾸며 낸 얼굴을 넣어서, 얼굴로 여는 순서가 맞는지 본다.
    private static func face(_ folder: URL) async {
        let me = someone([1, 0]), stranger = someone([0.6, 0.8])
        let away = Away(loadOwner: { OwnerFace(prints: me.faces.map(\.print)) })
        let before = NSWorkspace.shared.frontmostApplication?.processIdentifier
        await away.start(.real, message: "점검 중이에요. 곧 걷혀요", camera: false, waits: true)
        for _ in 0..<120 { away.saw(me); await pause(1 / 30.0) }
        check("does not cover while the owner is sitting", away.isArmed && away.cover == nil)
        if let hint = away.hint?.window { save(hint, folder.appending(path: "hint.png")) }
        let leftAt = ProcessInfo.processInfo.systemUptime
        for _ in 0..<24 where away.cover == nil { away.saw(Look()); await pause(0.125) }
        check("covers when the owner leaves", away.cover != nil, String(format: "after %.2f s", ProcessInfo.processInfo.systemUptime - leftAt))
        guard away.cover != nil else { return }
        check("stays while the seat is empty", await !show(Look(), to: away, for: 3.5, folder))
        check("a stranger does not open it", await !show(stranger, to: away, for: 2, folder))
        let began = ProcessInfo.processInfo.systemUptime
        let since = { String(format: "%.2f s", ProcessInfo.processInfo.systemUptime - began) }
        let windows = away.cover?.windows ?? []
        check("the owner opens it", await show(me, to: away, for: 2, folder), "after \(since())")
        let shots = await film(windows.first)
        var usable = "", clear = ""
        for _ in 0..<150 where usable.isEmpty || clear.isEmpty {
            if usable.isEmpty, NSWorkspace.shared.frontmostApplication?.processIdentifier == before { usable = since() }
            if clear.isEmpty, !windows.contains(where: \.isVisible) { clear = since() }
            await pause(0.01)
        }
        check("the app used before is in front again", !usable.isEmpty, "after \(usable)")
        check("the screen is completely clear", !clear.isEmpty, "after \(clear)")
        for (n, shot) in shots.enumerated() { write(shot.image, folder.appending(path: "opening-\(n).png"), "\(String(format: "%.2f", shot.at - began)) s") }
        check("everything is put back after opening", !away.isOn && NSApp.presentationOptions.isEmpty)
        // 아무것도 누르지 않고 자리를 뜬 경우
        for _ in 0..<56 where !away.isOn { away.saw(Look()); await pause(0.125) }
        await pause(0.5)
        check("covers again when the owner leaves without using it", away.isOn && away.cover != nil)
        check("still stays while the seat is empty", await !show(Look(), to: away, for: 3.3, folder))
        away.finish()
        await pause(1.6)
        check("everything is put back", !away.isOn && NSApp.presentationOptions.isEmpty)
        // 덮기 전에 맥을 다시 쓴 경우
        await away.start(.real, message: "점검 중이에요. 곧 걷혀요", camera: false, waits: true)
        Away.secondsSinceUse = { 0.05 }
        for _ in 0..<20 { away.saw(me); await pause(0.1) }
        check("a bump while getting up does not cancel", away.isArmed)
        for _ in 0..<16 { away.saw(me); await pause(0.1) }
        check("using the Mac again cancels", !away.isOn && !away.isArmed && away.cover == nil)
        check("the Mac was not locked", !LockScreen.isShowing)
    }

    /// 등록 창에 꾸며 낸 얼굴을 넣어 단계마다 찍는다. 파일은 결과 폴더에 저장한다.
    private static func enroll(_ folder: URL) async {
        let file = folder.appending(path: "owner-face.json")
        let window = EnrollWindow(file: file)
        window.setFrameOrigin(NSPoint(x: NSScreen.main!.visibleFrame.maxX - 460, y: NSScreen.main!.visibleFrame.minY))
        window.orderFrontRegardless()
        window.saw(Look())
        await pause(0.4)
        save(window, folder.appending(path: "enroll-1.png"))
        for _ in 0..<3 { window.saw(someone([1, 0])) }
        window.saw(someone([1, 0], turn: 20))
        window.saw(someone([1, 0], nod: 12))
        await pause(0.6)
        save(window, folder.appending(path: "enroll-2.png"))
        check("nothing is saved before it is complete", OwnerFace.load(from: file) == nil)
        window.saw(someone([1, 0], turn: -20))
        window.saw(someone([1, 0], nod: -12))
        window.saw(someone([0.94, 0.34]))
        await pause(0.6)
        save(window, folder.appending(path: "enroll-3.png"))
        check("five faces are saved", OwnerFace.load(from: file)?.prints.count == 5)
    }

    /// 실제 크기로 20초 띄워 둔다. 화면 오른쪽 끝에 조금만 걸쳐 놓고, 쓰는 양은 밖에서 잰다.
    private static func power() async {
        let screen = NSScreen.main!.frame
        let window = CoverWindow(frame: screen.offsetBy(dx: screen.width - 48, dy: 0), message: "점검 중", fingerprint: nil)
        window.level = .floating
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()
        let walking = CommandLine.arguments.contains("--walking")
        for step in 0..<160 {
            if walking { window.screenView.tell("setPeople", [["x": 0.5 + 0.4 * sin(Double(step) * 0.1), "y": 0.4, "size": 0.14]]) }
            await pause(0.125)
        }
    }

    private static func press(_ character: String = "a", _ code: UInt16 = 0) {
        guard let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: NSApp.keyWindow?.windowNumber ?? 0, context: nil,
            characters: character, charactersIgnoringModifiers: character, isARepeat: false, keyCode: code
        ) else { return }
        NSApp.postEvent(event, atStart: false)
    }

    /// 이 앱이 띄운 창만 찍는다. 다른 창은 찍히지 않아서 화면 기록 권한이 필요 없다.
    private static func shoot(_ window: NSWindow) -> CGImage? {
        typealias Shot = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        return dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage")
            .flatMap { unsafeBitCast($0, to: Shot.self)(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue() }
    }

    /// 화면이 걷히는 동안을 이어서 찍는다. 파일로 바꾸는 일은 오래 걸려서 나중에 한다.
    private static func film(_ window: NSWindow?) async -> [(at: TimeInterval, image: CGImage)] {
        var shots: [(at: TimeInterval, image: CGImage)] = []
        for _ in 0..<8 {
            if let window, window.isVisible, let image = shoot(window) { shots.append((ProcessInfo.processInfo.systemUptime, image)) }
            await pause(0.012)
        }
        return shots
    }

    private static func save(_ window: NSWindow, _ url: URL) {
        write(shoot(window), url)
    }

    private static func write(_ image: CGImage?, _ url: URL, _ detail: String? = nil) {
        let png = image.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
        check("picture \(url.lastPathComponent)", (try? png?.write(to: url)) != nil, detail ?? image.map { "\($0.width)x\($0.height)" } ?? "")
    }
}
#endif
