import AppKit
import LocalAuthentication
import ServiceManagement
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let away = Away()
    private lazy var fans = FanWatch(isAway: { [away] in away.isOn && !away.isArmed })
    private lazy var speaker = SpeakerGuard()
    private lazy var tab = CafeTab(isAway: { [away] in away.isOn && !away.isArmed })
    /// 아이콘을 오른쪽 클릭하면 나오는 짧은 메뉴
    private(set) lazy var menu = makeMenu()
    private lazy var settings = SettingsModel(read: { [unowned self] in settingsState }, act: { [unowned self] in change($0) })
    private(set) var settingsWindow: SettingsWindow?
    private(set) var guideWindow: GuideWindow?
    private(set) lazy var popover = makePopover()
    private lazy var panel = PanelModel(read: { [unowned self] in panelState }, act: { [unowned self] in act($0) })
    private var panelClosedAt: TimeInterval = 0
    private var lastApp: NSRunningApplication?
    private(set) var item: NSStatusItem?
    private var window: NSWindow?
    private var preview: ScreenView?
    private var enrollWindow: EnrollWindow?
    private let enrollButton = NSButton(title: "", target: nil, action: nil)

    private var message: String {
        get { UserDefaults.standard.string(forKey: "message") ?? Message.standard }
        set { UserDefaults.standard.set(newValue, forKey: "message") }
    }

    func applicationDidFinishLaunching(_: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: "카페 모드")
        item.button?.target = self
        item.button?.action = #selector(iconPressed)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        self.item = item
        enrollButton.target = self
        enrollButton.action = #selector(enroll)
        enrollButton.isHidden = FaceReader.version == nil
        showFaceState()
        #if DEBUG
        if SelfCheck.run(away, icon: item.button, openWindow: { self.showWindow(); return self.window }) { return }
        #endif

        fans?.start()
        speaker?.start()
        tab.start()

        // 메뉴 막대에만 있는 앱이라, 처음 켰을 때는 무엇이 생겼는지 안내한다.
        if !UserDefaults.standard.bool(forKey: "opened") {
            UserDefaults.standard.set(true, forKey: "opened")
            showGuide()
        }
    }

    /// 아이콘이 많으면 노치 뒤에 가려질 수 있다. 앱을 다시 열면 창으로 쓸 수 있게 한다.
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        showWindow()
        return false
    }

    /// 얼굴을 등록하거나 지우면 단추와 설정 창의 말이 바뀐다.
    func showFaceState() {
        enrollButton.title = OwnerFace.current == nil ? "얼굴 등록…" : "얼굴 다시 등록…"
        settings.refresh()
    }

    private func makePopover() -> NSPopover {
        let popover = NSPopover()
        let content = NSHostingController(rootView: Panel(model: panel))
        content.sizingOptions = .preferredContentSize
        popover.contentViewController = content
        popover.behavior = .transient
        popover.delegate = self
        return popover
    }

    @objc private func iconPressed() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true { return showMenu() }
        togglePanel()
    }

    func togglePanel() {
        if popover.isShown { return popover.performClose(nil) }
        // 열린 패널은 아이콘을 누르는 순간 먼저 닫힌다. 그 누름으로 다시 열리지 않게 한다.
        guard let icon = item?.button, ProcessInfo.processInfo.systemUptime - panelClosedAt > 0.2 else { return }
        panel.isShown(true)
        lastApp = NSApp.isActive ? nil : NSWorkspace.shared.frontmostApplication
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: icon.bounds, of: icon, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func popoverDidClose(_: Notification) {
        panelClosedAt = ProcessInfo.processInfo.systemUptime
        panel.isShown(false)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.1))
            giveBackFocus()
        }
    }

    /// 패널만 보고 닫았으면 쓰던 앱에서 바로 이어 칠 수 있게 한다. 우리 창을 열었거나 화면을 덮고 있으면 그대로 둔다.
    private func giveBackFocus() {
        defer { lastApp = nil }
        guard let lastApp, NSApp.isActive, !popover.isShown, NSApp.modalWindow == nil, !(away.isOn && !away.isArmed),
              !NSApp.windows.contains(where: { $0.isVisible && $0.styleMask.contains(.titled) }) else { return }
        NSApp.yieldActivation(to: lastApp)
        lastApp.activate()
    }

    func showMenu() {
        popover.close()
        item?.menu = menu
        item?.button?.performClick(nil)
        item?.menu = nil
    }

    private var panelState: PanelState {
        PanelState(
            hasFace: OwnerFace.current != nil, canUseFace: FaceReader.version != nil,
            fan: fans?.summary, fanIsOn: fans?.isOn ?? false, calmed: fans?.calmed?.name,
            speaker: speaker?.state, speakerIsOn: speaker?.isOn ?? false,
            drink: PanelState.Drink(tab.visit, remindAfter: tab.remindAfter, at: .now)
        )
    }

    func act(_ action: PanelModel.Action) {
        switch action {
        case .fan(let isOn): fans?.isOn = isOn
        case .restore: fans?.restore()
        case .speaker(let isOn): speaker?.isOn = isOn
        case .listen: speaker?.release()
        case .drink: tab.order()
        case .settings: popover.close(); showSettings()
        case .away: popover.close(); startAway()
        case .enroll: popover.close(); enroll()
        case .receipt: popover.close(); tab.showReceipt()
        case .coffee: popover.close(); openCoffee()
        }
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let items: [(String, Selector)?] = [
            ("자리 비우기", #selector(startAway)),
            nil,
            ("설정…", #selector(showSettings)),
            ("카페 모드 끝내기", #selector(quit)),
        ]
        for entry in items {
            guard let (title, action) = entry else { menu.addItem(.separator()); continue }
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        return menu
    }

    func showGuide() {
        guideWindow?.close()
        let window = GuideWindow(model: settings, message: message, onTry: { [weak self] in self?.startTrial() }, onDone: { [weak self] in self?.endGuide() })
        guideWindow = window
        settings.refresh()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// 안내를 마치면 진짜 패널을 열어 아이콘이 어디 있는지 보여 준다. 노치에 가려졌으면 창을 대신 연다.
    func endGuide() {
        guideWindow?.close()
        guideWindow = nil
        if item?.button?.window?.occlusionState.contains(.visible) == true { togglePanel() } else { showWindow() }
    }

    @objc func showSettings() {
        let window = settingsWindow ?? SettingsWindow(model: settings)
        settingsWindow = window
        let wasOpen = window.isVisible
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        // 열자마자 문구가 선택되어 있으면 실수로 지우기 쉽다.
        if !wasOpen { DispatchQueue.main.async { window.makeFirstResponder(nil) } }
    }

    private var settingsState: SettingsState {
        SettingsState(
            message: message, buddy: BuddyChoice.current, canUseFace: FaceReader.version != nil, hasFace: OwnerFace.current != nil,
            hasFaceFile: FileManager.default.fileExists(atPath: OwnerFace.file.path),
            fan: fans?.level, fanNow: fans?.summary ?? "", guardsSpeaker: speaker?.isOn,
            reminder: tab.remindAfter, opensAtLogin: SMAppService.mainApp.status == .enabled
        )
    }

    func change(_ action: SettingsModel.Action) {
        switch action {
        case .message(let text):
            message = Message.clean(text)
            preview?.tell("setMessage", message)
        case .buddy(let buddy):
            BuddyChoice.current = buddy
            preview?.tell("setCharacter", buddy.pick())
        case .enroll: enroll()
        case .eraseFace: eraseFace()
        case .preview: showWindow()
        case .fan(let level): fans?.level = level
        case .tryFan: Task { await fans?.tell() }
        case .speaker(let isOn): speaker?.isOn = isOn
        case .reminder(let seconds): tab.remindAfter = seconds
        case .login(let isOn): openAtLogin(isOn)
        case .guide: showGuide()
        case .home: NSWorkspace.shared.open(Links.home)
        case .coffee: openCoffee()
        case .quit: quit()
        }
    }

    private func openAtLogin(_ isOn: Bool) {
        let service = SMAppService.mainApp
        do {
            if isOn { try service.register() } else { try service.unregister() }
        } catch {
            // 사용자가 시스템 설정에서 꺼 둔 경우에는 아래에서 그 화면을 열어 준다.
            guard service.status == .requiresApproval else { return tell("자동 실행을 바꾸지 못했어요", error.localizedDescription) }
        }
        if isOn, service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    private func openCoffee() { NSWorkspace.shared.open(Links.coffee) }

    /// 앱을 끄면 되돌릴 방법이 없어지므로, 조용히 시킨 프로그램과 막아 둔 스피커를 먼저 되돌린다.
    func applicationWillTerminate(_: Notification) {
        fans?.restore()
        speaker?.release()
    }

    @objc private func startAway() {
        enrollWindow?.close()
        Task { await away.start(.real, message: message) }
    }

    @objc private func startTrial() {
        enrollWindow?.close()
        Task { await away.start(.trial, message: message) }
    }

    @objc private func showWindow() {
        let window = self.window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let preview = ScreenView(message: message, preview: true)
        self.preview = preview
        let buttons = NSStackView(views: [
            NSButton(title: "설정…", target: self, action: #selector(showSettings)),
            enrollButton,
            NSView(),
            NSButton(title: "30초만 체험하기", target: self, action: #selector(startTrial)),
            NSButton(title: "자리 비우기", target: self, action: #selector(startAway)),
        ])
        buttons.edgeInsets = NSEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        let content = NSStackView(views: [preview, buttons])
        content.orientation = .vertical
        content.spacing = 0
        buttons.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        preview.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 672),
            styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false
        )
        window.title = "카페 모드"
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 640, height: 464)
        window.contentView = content
        window.center()
        return window
    }

    @objc private func enroll() {
        if let enrollWindow { return enrollWindow.makeKeyAndOrderFront(nil) }
        Task { [self] in
            // 다른 사람이 자기 얼굴을 등록하지 못하게 주인부터 확인한다. 지문이 안 되면 맥의 암호 창이 뜬다.
            let isOwner = try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "얼굴 등록")
            guard isOwner == true, enrollWindow == nil else { return }
            guard await PeopleWatcher.askPermission() else {
                return tell("카메라를 쓸 수 없어요", "시스템 설정의 개인정보 보호 및 보안 > 카메라에서 카페 모드를 켜 주세요.")
            }
            let window = EnrollWindow()
            window.onSave = { [weak self] in self?.showFaceState() }
            window.onTry = { [weak self] in self?.startTrial() }
            window.onClose = { [weak self] in self?.enrollWindow = nil }
            enrollWindow = window
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            await window.begin()
        }
    }

    private func eraseFace() {
        do { try OwnerFace.erase() } catch { tell("얼굴을 지우지 못했어요", error.localizedDescription) }
        showFaceState()
    }

    private func tell(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
