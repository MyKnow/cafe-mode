#if DEBUG
import AppKit
import SwiftUI

/// 창과 알림이 제대로 열리고 닫히는지 보고, 모양을 찍는다.
extension SelfCheck {
    static func main(_ app: AppDelegate) async {
        app.showPreview()
        await pause(1.5)
        save(app.previewWindow, "main.png")
        let titles = app.menu.items.map(\.title)
        check("menu has everything", titles.contains("설정…") && titles.contains("카페 모드 끝내기"), titles)
        // 노치 뒤에 숨으면 자리는 있어도 보이지 않는다고 나온다.
        let bar = app.item?.button?.window
        check("icon is in the menu bar", bar?.occlusionState.contains(.visible) == true, bar.map { "\($0.frame)" } ?? "no place")
    }

    /// 진짜 패널을 열었다 닫고, 꾸며 낸 상태들을 찍는다.
    static func panel(_ app: AppDelegate) async {
        // 앱을 켠 직후에는 아이콘이 아직 자리를 잡지 못했다.
        await pause(1.5)
        note("icon: \(app.item?.button?.window.map { "\($0.frame), visible \($0.occlusionState.contains(.visible))" } ?? "no window")")
        let before = NSWorkspace.shared.frontmostApplication, wasActive = NSApp.isActive
        app.togglePanel()
        await pause(0.8)
        let window = app.popover.window
        check("opens under the icon", app.popover.isShown && window != nil, window.map { "\($0.frame)" } ?? "")
        if let window {
            check("takes keys", window.isKeyWindow)
            check("fits the screen", window.screen?.frame.contains(window.frame) == true)
            save(window, "panel-real.png")
        }
        app.togglePanel()
        await pause(1.5)
        check("closes again", !app.popover.isShown)
        let after = NSWorkspace.shared.frontmostApplication
        let open = NSApp.windows.filter { $0.isVisible && $0.styleMask.contains(.titled) }.map { "\(type(of: $0)) \($0.title)" }
        check("gives the focus back", after == before, "\(before?.localizedName ?? "-") -> \(after?.localizedName ?? "-"), active at first \(wasActive), windows \(open)")

        // 메뉴가 열려 있는 동안에는 코드가 멈추므로, 열리면 바로 닫히게 해 둔다.
        var opened = 0
        let watch = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: app.menu, queue: nil) { note in
            opened += 1
            let menu = note.object as? NSMenu
            RunLoop.main.perform(inModes: [.common, .eventTracking]) { menu?.cancelTracking() }
        }
        app.showMenu()
        check("right click opens the menu", opened == 1 && app.item?.menu == nil, opened)
        NotificationCenter.default.removeObserver(watch)
        await pause(0.5)
        app.togglePanel()
        await pause(0.5)
        app.act(.settings)
        await pause(1.5)
        check("settings opens its window", app.settingsWindow?.isKeyWindow == true && !app.popover.isShown)

        let states = [
            PanelState(fan: "지금 팬이 멈춰 있어요", speaker: .waiting),
            PanelState(hasFace: true, fan: "지금 2,502rpm, 조용한 편", speaker: .guarding, drink: .init(count: 2, since: 50 * 60, won: 23.6, left: 0.58)),
            PanelState(hasFace: true, fan: "지금 6,120rpm, 시끄러운 편", fanIsOn: false, calmed: "Google Chrome", speaker: .dropped, drink: .init(count: 1, since: 7000, won: 0.4, left: 0.03)),
        ]
        await saveInBothLooks("panel") {
            NSWindow(contentViewController: NSHostingController(rootView: HStack(alignment: .top, spacing: 16) {
                ForEach(states.indices, id: \.self) { n in
                    Panel(model: Model(read: { states[n] }, act: { _ in })).background(Color(nsColor: .windowBackgroundColor))
                }
            }.padding(16).background(.gray)))
        }
    }

    /// 진짜 설정은 바꾸지 않고 창과 단축키만 보고, 꾸며 낸 값으로 모양을 찍는다.
    static func settings(_ app: AppDelegate) async {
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
        save(window, "settings-real.png")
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

        var sample = SettingsState(
            message: "화장실 다녀올게요", buddy: BuddyChoice(id: "dot/cat"), hasFace: true, hasFaceFile: true,
            fan: .normal, fanRaised: 0.42, fanNow: "지금 2,502rpm, 조용한 편", guardsSpeaker: true, opensAtLogin: true
        )
        let model = Model(read: { sample }, act: {
            if case .message(let text) = $0 { sample.message = Message.clean(text) }
            if case .buddy(let buddy) = $0 { sample.buddy = buddy }
        })
        await saveInBothLooks("settings") { SettingsWindow(model: model) }
    }

    /// 안내를 끝내면 패널이 열리는지 보고, 단계마다 모양을 찍는다.
    static func guide(_ app: AppDelegate) async {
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
            let model = Model(read: { SettingsState(hasFace: hasFace) }, act: { _ in })
            let window = GuideWindow(model: model, message: Message.standard, step: step, onTry: {}, onDone: {})
            window.makeKeyAndOrderFront(nil)
            await pause(1.8)
            save(window, "guide-\(name).png")
            window.orderOut(nil)
        }
    }

    /// 다른 앱을 쓰는 동안 알림의 두 단추가 첫 클릭에 듣는지 보고, 모든 알림의 모양을 찍는다. 진짜 마우스는 움직이지 않는다.
    static func notice(_: AppDelegate) async {
        let front = NSWorkspace.shared.frontmostApplication
        for (name, x) in [("close", 22.0), ("action", 80.0)] {
            var pressed = false
            let notice = Notice("점검", "단추를 눌러 봅니다.", symbol: "fan.fill", button: "조용히 시키기") { pressed = true }
            await pause(0.5)
            click(notice.window, fromRight: x)
            await pause(0.5)
            check("\(name) button works at the first click", !notice.window.isVisible && pressed == (name == "action"), "pressed \(pressed)")
        }
        let brief = Notice("점검", "곧 사라집니다.", symbol: "fan.fill", seconds: 1)
        await pause(1.8)
        check("goes away by itself", !brief.window.isVisible)
        check("does not take the focus", NSWorkspace.shared.frontmostApplication == front)

        await saveInBothLooks("notice") {
            NSWindow(contentViewController: NSHostingController(rootView: VStack(spacing: 14) {
                NoticeView(title: "팬 소리가 커졌어요", detail: "Google Chrome에서 CPU를 많이 쓰고 있어요 (312%).", symbol: "fan.fill", button: "조용히 시키기", other: "아직 괜찮아요")
                NoticeView(title: "팬 소리가 커졌어요", detail: "CPU를 많이 쓰는 프로그램은 없어요. 그래픽 작업 중이거나 바람구멍이 막혔을 수 있어요.", symbol: "fan.fill", button: nil, other: "아직 괜찮아요")
                NoticeView(title: "에어팟 프로 연결이 끊겼어요", detail: "소리가 새지 않게 맥북 스피커를 막아 뒀어요. 음량 키를 눌러도 다시 켜져요.", symbol: "speaker.slash.fill", button: "스피커로 듣기")
                NoticeView(title: "음료 시킨 지 2시간 됐어요", detail: "더 있을 거라면 한 잔 더 어때요?", symbol: "cup.and.saucer.fill", button: "주문했어요")
                HintView(text: "자리를 뜨면 화면을 덮을게요. 맥을 다시 쓰면 취소돼요.")
            }.padding(20).background(Color(nsColor: .underPageBackgroundColor))))
        }
    }

    private static func click(_ window: NSWindow, fromRight x: CGFloat) {
        let place = NSPoint(x: window.frame.width - x, y: window.frame.height / 2)
        for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: kind, location: place, modifierFlags: [], timestamp: .uptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )
            if let event { NSApp.sendEvent(event) }
        }
    }

    /// 등록 창에 꾸며 낸 얼굴을 넣어 단계마다 찍는다. 파일은 결과 폴더에 저장한다.
    static func enroll(_: AppDelegate) async {
        let owner = file("owner-face.json")
        let window = EnrollWindow(file: owner)
        window.setFrameOrigin(NSPoint(x: NSScreen.main!.visibleFrame.maxX - 460, y: NSScreen.main!.visibleFrame.minY))
        window.orderFrontRegardless()
        window.saw(Look())
        await pause(0.4)
        save(window, "enroll-1.png")
        for _ in 0..<3 { window.saw(someone([1, 0])) }
        window.saw(someone([1, 0], turn: 20))
        window.saw(someone([1, 0], nod: 12))
        await pause(0.6)
        save(window, "enroll-2.png")
        check("nothing is saved before it is complete", OwnerFace.load(from: owner) == nil)
        window.saw(someone([1, 0], turn: -20))
        window.saw(someone([1, 0], nod: -12))
        window.saw(someone([0.94, 0.34]))
        await pause(0.6)
        save(window, "enroll-3.png")
        check("five faces are saved", OwnerFace.load(from: owner)?.prints.count == 5)
    }

    /// 화면 쪽 얼굴을 모두 그려서 설정에 쓸 목록과 작은 그림을 결과 폴더의 characters에 만들고, 앱에 든 것과 같은지 본다.
    static func buddies(_: AppDelegate) async {
        let screen = ScreenView(message: "점검 중"), out = file("characters"), files = FileManager.default
        await pause(1.5)
        guard let list = try? await screen.evaluateJavaScript("JSON.stringify(Face.families, null, 1)") as? String,
              let families = try? JSONDecoder().decode([Buddy.Family].self, from: Data(list.utf8)) else { return check("list", false) }
        try? files.removeItem(at: out)
        for family in families { try? files.createDirectory(at: out.appending(path: family.id), withIntermediateDirectories: true) }
        check("list written", (try? list.write(to: out.appending(path: "list.json"), atomically: true, encoding: .utf8)) != nil, families.map { "\($0.id) \($0.items.count)" })
        check("same list in the app", families == Buddy.families)
        var size = 0, missing: [String] = [], drawn: Set<Data> = []
        for buddy in families.flatMap(\.items) {
            let png = (try? await screen.evaluateJavaScript("""
            (() => {
              const canvas = document.createElement('canvas'), face = new Face(canvas);
              face.wear('\(buddy.id)');
              face.resize(36, 2);
              face.draw(Face.moods.calm, 1, [{ x: 0, y: 0 }, { x: 0, y: 0 }]);
              return canvas.toDataURL().split(',')[1];
            })()
            """) as? String).flatMap { Data(base64Encoded: $0) } ?? Data()
            try? png.write(to: out.appending(path: "\(buddy.id).png"))
            size += png.count
            drawn.insert(png)
            if Buddy.picture(buddy.id) == nil { missing.append(buddy.id) }
        }
        check("every picture is different", drawn.count == families.flatMap(\.items).count, "\(drawn.count) pictures, \(size / 1024) KB")
        check("every picture is in the app", missing.isEmpty, missing.count)
    }
}
#endif
