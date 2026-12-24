#if DEBUG
import AppKit

/// 자리 비움 화면을 덮고 걷는 순서를 본다.
extension SelfCheck {
    private static let message = "점검 중이에요. 곧 걷혀요"

    /// 화면을 덮지 않고 작은 창에 띄워 모양만 찍는다.
    static func window(_: AppDelegate) async {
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
        save(window, "1-passer-by.png")
        window.screenView.tell("touched", 15)
        window.emphasizeUnlock()
        await pause(0.9)
        save(window, "2-touched.png")
        window.screenView.tell("welcome")
        await pause(0.6)
        save(window, "3-welcome.png")
        let text = try? await window.screenView.evaluateJavaScript("document.getElementById('message').textContent") as? String
        check("page follows the app", text == "어서 오세요!", text ?? "no answer")
    }

    /// 실제로 모든 모니터를 5초쯤 덮고, 덮는 동안과 걷힌 뒤의 상태를 적는다.
    static func full(_ app: AppDelegate) async {
        let away = app.away, before = NSWorkspace.shared.frontmostApplication
        await away.start(.real, message: message, camera: false)
        await pause(1)
        let me = Int(ProcessInfo.processInfo.processIdentifier)
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        let mine = list.filter { $0[kCGWindowOwnerPID as String] as? Int == me }
        let top = list.first { ($0[kCGWindowAlpha as String] as? Double ?? 0) > 0 }
        check("covers every place", away.cover?.windows.map(\.frame) == Cover.places(), "places: \(Cover.places()), displays: \(NSScreen.screens.count)")
        let front = "\(top?[kCGWindowOwnerName as String] ?? "?") at level \(top?[kCGWindowLayer as String] ?? "?")"
        check(
            "nothing is above it", top?[kCGWindowOwnerPID as String] as? Int == me,
            "front window: \(front) (cover: \(NSWindow.Level.shielding.rawValue)), windows below: \(list.count - mine.count)"
        )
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
        save(away.cover?.windows.first, "full.png")
        let leaked = try? await page?.evaluateJavaScript("window.leaked === true") as? Bool
        check("key presses are swallowed", leaked == false)

        away.finish()
        await pause(1.6)
        check("everything is put back", isPutBack(away) && NSApp.activationPolicy() == .accessory
            && !NSApp.windows.contains { $0 is CoverWindow && $0.isVisible })
        check("the app used before is in front again", NSWorkspace.shared.frontmostApplication == before)
        check("the Mac was not locked", !LockScreen.isShowing)
    }

    /// 체험이 esc 한 번에 걷히고, 만져도 잠그지 않는지 본다.
    static func trial(_ app: AppDelegate) async {
        let away = app.away
        await away.start(.trial, message: message, camera: false)
        await pause(AwayRules.settling + 0.2)
        press()
        await pause(0.5)
        check("a touch never starts the countdown", away.rules?.lockAt == nil)
        save(away.cover?.windows.first, "trial.png")
        press("\u{1b}", 53)
        await pause(1.6)
        check("esc lifts it", isPutBack(away))
    }

    /// 실제로 모든 모니터를 20초쯤 덮는다. 카메라 대신 꾸며 낸 얼굴을 넣어서, 얼굴로 여는 순서가 맞는지 본다.
    static func face(_: AppDelegate) async {
        let me = someone([1, 0]), stranger = someone([0.6, 0.8])
        let away = Away(loadOwner: { OwnerFace(prints: me.faces.map(\.print)) })
        let before = NSWorkspace.shared.frontmostApplication
        await away.start(.real, message: message, camera: false, waits: true)
        for _ in 0..<120 { away.saw(me); await pause(1 / 30.0) }
        check("does not cover while the owner is sitting", away.isArmed && away.cover == nil)
        save(away.hint?.window, "hint.png")
        let leftAt = TimeInterval.uptime
        for _ in 0..<24 where away.cover == nil { away.saw(Look()); await pause(0.125) }
        check("covers when the owner leaves", away.cover != nil, String(format: "after %.2f s", .uptime - leftAt))
        guard away.cover != nil else { return }
        check("stays while the seat is empty", await !show(Look(), to: away, for: 3.5))
        check("a stranger does not open it", await !show(stranger, to: away, for: 2))
        let began = TimeInterval.uptime
        let since = { String(format: "%.2f s", .uptime - began) }
        let windows = away.cover?.windows ?? []
        check("the owner opens it", await show(me, to: away, for: 2), "after \(since())")
        let shots = await film(windows.first)
        var usable = "", clear = ""
        for _ in 0..<150 where usable.isEmpty || clear.isEmpty {
            if usable.isEmpty, NSWorkspace.shared.frontmostApplication == before { usable = since() }
            if clear.isEmpty, !windows.contains(where: \.isVisible) { clear = since() }
            await pause(0.01)
        }
        check("the app used before is in front again", !usable.isEmpty, "after \(usable)")
        check("the screen is completely clear", !clear.isEmpty, "after \(clear)")
        for (n, shot) in shots.enumerated() { save(shot.image, "opening-\(n).png", String(format: "%.2f s", shot.at - began)) }
        check("everything is put back after opening", isPutBack(away))
        // 아무것도 누르지 않고 자리를 뜬 경우
        for _ in 0..<56 where !away.isOn { away.saw(Look()); await pause(0.125) }
        await pause(0.5)
        check("covers again when the owner leaves without using it", away.isOn && away.cover != nil)
        check("still stays while the seat is empty", await !show(Look(), to: away, for: 3.3))
        away.finish()
        await pause(1.6)
        check("everything is put back", isPutBack(away))
        // 덮기 전에 맥을 다시 쓴 경우
        await away.start(.real, message: message, camera: false, waits: true)
        Away.secondsSinceUse = { 0.05 }
        for _ in 0..<20 { away.saw(me); await pause(0.1) }
        check("a bump while getting up does not cancel", away.isArmed)
        for _ in 0..<16 { away.saw(me); await pause(0.1) }
        check("using the Mac again cancels", !away.isOn && !away.isArmed && away.cover == nil)
        check("the Mac was not locked", !LockScreen.isShowing)
    }

    /// 실제 크기로 20초 띄워 둔다. 화면 오른쪽 끝에 조금만 걸쳐 놓고, 쓰는 양은 밖에서 잰다.
    /// --walking을 붙이면 사람이 오가는 것처럼 꾸민다.
    static func power(_: AppDelegate) async {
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

    // MARK: 꾸며 낸 얼굴과 손

    static func someone(_ numbers: [Float], turn: Double = 0, nod: Double = 0) -> Look {
        Look(
            people: [Person(x: 0.5, y: 0.45, size: 0.4)],
            faces: [NearFace(print: FacePrint(numbers: numbers, version: 1), turn: turn, nod: nod, width: 0.2)]
        )
    }

    /// 카메라가 본 것처럼 알려 준다. 가까운 얼굴이 있으면 1초에 서른 번, 없으면 여덟 번이다. 화면이 걷히면 true를 돌려준다.
    private static func show(_ look: Look, to away: Away, for seconds: Double) async -> Bool {
        let gap = look.faces.isEmpty ? 0.125 : 1 / 30.0
        for _ in 0..<Int(seconds / gap) {
            if away.rules?.lockAt != nil || Away.secondsSinceUse() < 1 {
                // 점검하는 동안 누가 맥을 쓰려고 했다. 잠그지 않고 바로 비켜 준다.
                check("stopped because somebody touched the Mac", false)
                away.finish()
                await pause(1.6)
                finish()
            }
            away.saw(look)
            if away.cover == nil { return true }
            await pause(gap)
        }
        return false
    }

    private static func isPutBack(_ away: Away) -> Bool { !away.isOn && NSApp.presentationOptions.isEmpty }

    private static func press(_ character: String = "a", _ code: UInt16 = 0) {
        guard let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: .uptime,
            windowNumber: NSApp.keyWindow?.windowNumber ?? 0, context: nil,
            characters: character, charactersIgnoringModifiers: character, isARepeat: false, keyCode: code
        ) else { return }
        NSApp.postEvent(event, atStart: false)
    }

    /// 화면이 걷히는 동안을 이어서 찍는다. 파일로 바꾸는 일은 오래 걸려서 나중에 한다.
    private static func film(_ window: NSWindow?) async -> [(at: TimeInterval, image: CGImage)] {
        var shots: [(at: TimeInterval, image: CGImage)] = []
        for _ in 0..<8 {
            if let window, window.isVisible, let image = shoot(window) { shots.append((.uptime, image)) }
            await pause(0.012)
        }
        return shots
    }
}
#endif
