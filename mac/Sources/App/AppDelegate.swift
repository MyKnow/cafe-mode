import AppKit
import ServiceManagement

/// 앱의 부품을 만들어 잇고, 창에서 시킨 일을 맡은 부품에 넘긴다.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let away = Away()
    private lazy var fans = FanWatch(isAway: { [away] in away.isAway })
    private lazy var speaker = SpeakerGuard()
    private lazy var tab = CafeTab(isAway: { [away] in away.isAway })

    private(set) var item: NSStatusItem?
    /// 아이콘을 오른쪽 클릭하면 나오는 짧은 메뉴
    private(set) lazy var menu = makeMenu()
    private lazy var panel = Model(read: { [unowned self] in panelState }, act: { [unowned self] in act($0) })
    private lazy var settings = Model(read: { [unowned self] in settingsState }, act: { [unowned self] in act($0) })
    private(set) lazy var popover = PanelPopover(model: panel, isAway: { [away] in away.isAway })
    private(set) var settingsWindow: SettingsWindow?
    private(set) var guideWindow: GuideWindow?
    private(set) var previewWindow: PreviewWindow?
    private var enrollWindow: EnrollWindow?

    @Saved("message") private(set) var message = Message.standard
    @Saved("opened") private(set) var hasOpened = false

    // MARK: 켜고 끌 때

    func applicationDidFinishLaunching(_: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: "카페 모드")
        item.button?.target = self
        item.button?.action = #selector(iconPressed)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        self.item = item
        FaceReader.warmUp()
        #if DEBUG
        if SelfCheck.run(self) { return }
        #endif

        fans?.start()
        speaker?.start()
        tab.start()

        // 메뉴 막대에만 있는 앱이라, 처음 켰을 때는 무엇이 생겼는지 안내한다.
        if !hasOpened {
            hasOpened = true
            showGuide()
        }
    }

    /// 아이콘이 많으면 노치 뒤에 가려질 수 있다. 앱을 다시 열면 창으로 쓸 수 있게 한다.
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        showPreview()
        return false
    }

    /// 앱을 끄면 되돌릴 방법이 없어지므로, 조용히 시킨 프로그램과 막아 둔 스피커를 먼저 되돌린다.
    func applicationWillTerminate(_: Notification) {
        fans?.restore()
        speaker?.release()
    }

    // MARK: 메뉴 막대

    @objc private func iconPressed() {
        let event = NSApp.currentEvent
        let isRight = event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true
        if isRight { showMenu() } else { togglePanel() }
    }

    func togglePanel() {
        if let icon = item?.button { popover.toggle(under: icon) }
    }

    func showMenu() {
        popover.close()
        item?.menu = menu
        item?.button?.performClick(nil)
        item?.menu = nil
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "자리 비우기", action: #selector(startAway), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "설정…", action: #selector(showSettings), keyEquivalent: "")
        menu.addItem(withTitle: "카페 모드 끝내기", action: #selector(quit), keyEquivalent: "")
        menu.items.forEach { $0.target = self }
        return menu
    }

    // MARK: 창에 보여 줄 상태와, 창에서 시킨 일

    private var panelState: PanelState {
        PanelState(
            hasFace: OwnerFace.current != nil, canUseFace: FaceReader.isUsable,
            fan: fans?.summary, fanIsOn: fans?.isOn ?? false, calmed: fans?.calmed?.name,
            speaker: speaker?.state, speakerIsOn: speaker?.isOn ?? false,
            drink: PanelState.Drink(tab.visit, remindAfter: tab.remindAfter, at: .now)
        )
    }

    private var settingsState: SettingsState {
        SettingsState(
            message: message, buddy: BuddyChoice.current, canUseFace: FaceReader.isUsable, hasFace: OwnerFace.current != nil,
            hasFaceFile: FileManager.default.fileExists(atPath: OwnerFace.file.path),
            fan: fans?.level, fanRaised: fans?.raisedLimit, fanNow: fans?.summary ?? "", guardsSpeaker: speaker?.isOn,
            reminder: tab.remindAfter, opensAtLogin: SMAppService.mainApp.status == .enabled
        )
    }

    func act(_ action: Action) {
        switch action {
        case .away: popover.close(); startAway()
        case .message(let text):
            message = Message.clean(text)
            previewWindow?.screenView.tell("setMessage", message)
        case .buddy(let buddy):
            BuddyChoice.current = buddy
            previewWindow?.screenView.tell("setCharacter", buddy.pick())
        case .preview: showPreview()
        case .enroll: popover.close(); enroll()
        case .eraseFace: eraseFace()
        case .fan(let isOn): fans?.isOn = isOn
        case .fanLevel(let level): fans?.choose(level)
        case .resetFan: if let fans { fans.choose(fans.level) }
        case .tryFan: Task { await fans?.tell() }
        case .restore: fans?.restore()
        case .speaker(let isOn): speaker?.isOn = isOn
        case .listen: speaker?.release()
        case .drink: tab.order()
        case .reminder(let seconds): tab.remindAfter = seconds
        case .receipt: popover.close(); tab.showReceipt()
        case .settings: popover.close(); showSettings()
        case .guide: showGuide()
        case .login(let isOn): openAtLogin(isOn)
        case .home: NSWorkspace.shared.open(Links.home)
        case .coffee: popover.close(); NSWorkspace.shared.open(Links.coffee)
        case .quit: quit()
        }
    }

    @objc func startAway() { start(.real) }

    @objc func startTrial() { start(.trial) }

    private func start(_ mode: Away.Mode) {
        enrollWindow?.close()
        Task { await away.start(mode, message: message) }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    private func openAtLogin(_ isOn: Bool) {
        let service = SMAppService.mainApp
        do {
            if isOn { try service.register() } else { try service.unregister() }
        } catch {
            // 사용자가 시스템 설정에서 꺼 둔 경우에는 아래에서 그 화면을 열어 준다.
            guard service.status == .requiresApproval else { return warn("자동 실행을 바꾸지 못했어요", error.localizedDescription) }
        }
        if isOn, service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    // MARK: 창

    func showGuide() {
        guideWindow?.close()
        let window = GuideWindow(
            model: settings, message: message,
            onTry: { [weak self] in self?.startTrial() }, onDone: { [weak self] in self?.endGuide() }
        )
        guideWindow = window
        settings.refresh()
        window.comeToFront()
    }

    /// 안내를 마치면 진짜 패널을 열어 아이콘이 어디 있는지 보여 준다. 노치에 가려졌으면 창을 대신 연다.
    func endGuide() {
        guideWindow?.close()
        guideWindow = nil
        if item?.button?.window?.occlusionState.contains(.visible) == true { togglePanel() } else { showPreview() }
    }

    @objc func showSettings() {
        let window = settingsWindow ?? SettingsWindow(model: settings)
        settingsWindow = window
        let wasOpen = window.isVisible
        window.comeToFront()
        // 열자마자 문구가 선택되어 있으면 실수로 지우기 쉽다.
        if !wasOpen { DispatchQueue.main.async { window.makeFirstResponder(nil) } }
    }

    func showPreview() {
        let window = previewWindow ?? PreviewWindow(message: message, target: self)
        previewWindow = window
        window.comeToFront()
    }

    @objc func enroll() {
        if let enrollWindow { return enrollWindow.makeKeyAndOrderFront(nil) }
        Task { [self] in
            // 다른 사람이 자기 얼굴을 등록하지 못하게 주인부터 확인한다.
            guard await Owner.confirm("얼굴 등록"), enrollWindow == nil else { return }
            guard await PeopleWatcher.askPermission() else {
                return warn("카메라를 쓸 수 없어요", "시스템 설정의 개인정보 보호 및 보안 > 카메라에서 카페 모드를 켜 주세요.")
            }
            let window = EnrollWindow()
            window.onSave = { [weak self] in self?.showFaceState() }
            window.onTry = { [weak self] in self?.startTrial() }
            window.onClose = { [weak self] in self?.enrollWindow = nil }
            enrollWindow = window
            window.comeToFront()
            await window.begin()
        }
    }

    private func eraseFace() {
        do { try OwnerFace.erase() } catch { warn("얼굴을 지우지 못했어요", error.localizedDescription) }
        showFaceState()
    }

    /// 얼굴을 등록하거나 지우면 열려 있는 창의 말도 바꾼다.
    private func showFaceState() {
        previewWindow?.showFaceState()
        settings.refresh()
    }

    private func warn(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
