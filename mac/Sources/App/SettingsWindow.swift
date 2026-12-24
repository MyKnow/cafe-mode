import AppKit
import SwiftUI

/// 메뉴 막대에만 있는 앱은 ⌘C, ⌘V, ⌘W가 듣지 않는다. 이 창을 쓰는 동안에만 그 메뉴를 넣는다.
/// 자리 비움 화면에서 단축키로 빠져나갈 수 없도록 평소에는 비워 두고, 끝내기는 넣지 않는다.
final class SettingsWindow: NSWindow {
    private let model: Model<SettingsState>
    private lazy var keys = Self.makeKeys()

    init(model: Model<SettingsState>) {
        self.model = model
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 640),
            styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false
        )
        title = "카페 모드 설정"
        isReleasedWhenClosed = false
        let content = NSHostingController(rootView: SettingsView(model: model))
        content.sizingOptions = [.minSize]
        contentViewController = content
        let room = (NSScreen.main?.visibleFrame.height ?? 800) - 60
        setContentSize(NSSize(width: 460, height: min(1010, room)))
        center()
    }

    override func becomeKey() {
        super.becomeKey()
        NSApp.mainMenu = keys
        model.refresh()
    }

    override func resignKey() {
        super.resignKey()
        if NSApp.mainMenu === keys { NSApp.mainMenu = nil }
    }

    private static func makeKeys() -> NSMenu {
        let edit = NSMenu(title: "편집"), window = NSMenu(title: "윈도우"), main = NSMenu()
        edit.addItem(withTitle: "실행 취소", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "실행 복귀", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "오려두기", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "복사하기", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "붙여넣기", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "전체 선택", action: #selector(NSText.selectAll), keyEquivalent: "a")
        window.addItem(withTitle: "닫기", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        for menu in [NSMenu(title: "카페 모드"), edit, window] {
            main.addItem(withTitle: menu.title, action: nil, keyEquivalent: "").submenu = menu
        }
        return main
    }
}
