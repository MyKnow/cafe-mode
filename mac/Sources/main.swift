import AppKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    // 밖에서 kill로 꺼도 막아 둔 스피커 등을 되돌리고 끝낸다.
    signal(SIGTERM, SIG_IGN)
    let ending = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
    ending.setEventHandler { MainActor.assumeIsolated { NSApplication.shared.terminate(nil) } }
    ending.resume()
    withExtendedLifetime((delegate, ending)) { app.run() }
}
