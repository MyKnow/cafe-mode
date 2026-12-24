import AppKit

extension TimeInterval {
    /// 맥이 깨어 있던 시간(초). 시계를 바꿔도 어긋나지 않아서, 얼마나 지났는지 잴 때 쓴다. 잠자는 동안은 세지 않는다.
    static var uptime: TimeInterval { ProcessInfo.processInfo.systemUptime }
}

extension Timer {
    /// 정해진 간격(초)마다 action을 부른다. object가 사라지면 저절로 멈춘다. 그러려면 action에서 self 대신 $0을 써야 한다.
    /// tolerance만큼은 늦어도 된다. 맥이 다른 일과 묶어서 깨어나 배터리를 덜 쓴다.
    @MainActor @discardableResult
    static func every<Object: AnyObject & Sendable>(
        _ seconds: TimeInterval, tolerance: TimeInterval = 0, for object: Object,
        _ action: @escaping @MainActor @Sendable (Object) -> Void
    ) -> Timer {
        let timer = scheduledTimer(withTimeInterval: seconds, repeats: true) { [weak object] timer in
            guard let object else { return timer.invalidate() }
            MainActor.assumeIsolated { action(object) }
        }
        timer.tolerance = tolerance
        return timer
    }
}

extension NSWindow {
    /// 다른 앱을 쓰던 중이어도 맨 앞에 띄운다.
    func comeToFront() {
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
    }
}

extension NSRunningApplication {
    /// 우리 앱이 앞에 있을 때, 쓰던 앱에 자리를 돌려준다.
    @MainActor func comeBack() {
        NSApp.yieldActivation(to: self)
        activate()
    }
}
