#if DEBUG
import AppKit

/// 개발용 빌드에만 들어가는 자체 점검. 카메라를 켜지 않고, 맥을 잠그기 전에 끝난다.
/// 사용법: open -n -W CafeMode.app --args --selfcheck 이름 결과폴더 [--corner]
/// 결과폴더는 미리 만들어 두고 /부터 적는다. 거기에 이름.txt와 그림이 남는다. --corner를 붙이면 화면 전체 대신 오른쪽 아래 작은 자리만 덮는다.
@MainActor
enum SelfCheck {
    private static let kinds: [String: @MainActor (AppDelegate) async -> Void] = [
        // 창과 알림
        "main": main, "panel": panel, "settings": settings, "guide": guide, "notice": notice, "enroll": enroll, "buddies": buddies,
        // 맥과 이어진 기능
        "fan": fan, "speaker": speaker, "receipt": receipt, "login": login, "access": access,
        // 자리 비움. full, trial, face는 진짜로 화면을 덮는다.
        "window": window, "full": full, "trial": trial, "face": face, "power": power,
    ]

    private static var kind = ""
    private static var folder = URL.temporaryDirectory
    private static var lines: [String] = []

    /// 점검하라고 켠 것이 아니면 false이다.
    static func run(_ app: AppDelegate) -> Bool {
        let arguments = CommandLine.arguments
        guard let at = arguments.firstIndex(of: "--selfcheck"), arguments.count > at + 2 else { return false }
        kind = arguments[at + 1]
        folder = URL(fileURLWithPath: arguments[at + 2])
        if arguments.contains("--corner"), let screen = NSScreen.main?.visibleFrame {
            Cover.places = { [NSRect(x: screen.maxX - 756, y: screen.minY, width: 756, height: 491)] }
        }
        Task {
            if let body = kinds[kind] { await body(app) } else { check("known name", false, kinds.keys.sorted()) }
            finish()
        }
        return true
    }

    /// 결과를 적고 앱을 끝낸다.
    static func finish() -> Never {
        try? lines.joined(separator: "\n").write(to: file("\(kind).txt"), atomically: true, encoding: .utf8)
        exit(0)
    }

    static func check(_ name: String, _ ok: Bool, _ detail: Any = "") {
        note("\(ok ? "ok  " : "FAIL") \(name) \(detail)")
    }

    static func note(_ line: String) { lines.append(line) }

    static func file(_ name: String) -> URL { folder.appending(path: name) }

    static func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    // MARK: 그림으로 남기기

    static func save(_ window: NSWindow?, _ name: String) {
        if let window { save(shoot(window), name) }
    }

    static func save(_ image: CGImage?, _ name: String, _ detail: String? = nil) {
        let png = image.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
        check("picture \(name)", (try? png?.write(to: file(name))) != nil, detail ?? image.map { "\($0.width)x\($0.height)" } ?? "")
    }

    /// 창을 밝은 화면과 어두운 화면으로 한 번씩 띄워 찍는다.
    static func saveInBothLooks(_ name: String, _ make: () -> NSWindow) async {
        for (look, suffix) in [(NSAppearance.Name.aqua, "light"), (.darkAqua, "dark")] {
            let window = make()
            window.appearance = NSAppearance(named: look)
            window.makeKeyAndOrderFront(nil)
            await pause(0.8)
            save(window, "\(name)-\(suffix).png")
            window.orderOut(nil)
        }
    }

    /// 이 앱이 띄운 창만 찍는다. 다른 창은 찍히지 않아서 화면 기록 권한이 필요 없다.
    static func shoot(_ window: NSWindow) -> CGImage? {
        typealias Shot = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        return dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage")
            .flatMap { unsafeBitCast($0, to: Shot.self)(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue() }
    }
}
#endif
