import AppKit
import SwiftUI

final class GuideWindow: NSWindow {
    init(model: Model<SettingsState>, message: String, step: Guide.Step = .eyes, onTry: @escaping () -> Void, onDone: @escaping () -> Void) {
        super.init(
            contentRect: NSRect(origin: .zero, size: Guide.size),
            styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false
        )
        title = "카페 모드 시작하기"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        appearance = NSAppearance(named: .darkAqua)
        let screen = ScreenView(message: message, preview: true)
        screen.tell("setHint", false)
        let guide = Guide(model: model, screen: screen, onTry: onTry, onDone: onDone, step: step)
        // 제목 막대 밑까지 그림을 채운다.
        let content = NSHostingView(rootView: guide)
        content.safeAreaRegions = []
        contentView = content
        setContentSize(Guide.size)
        center()
    }
}
