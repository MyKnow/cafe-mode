import AppKit

/// 맥의 진짜 잠금 화면. 암호는 이 앱이 받지 않고, 여기나 맥의 암호 창(Owner.confirm)에서 받는다.
enum LockScreen {
    static let locked = Notification.Name("com.apple.screenIsLocked")
    static let unlocked = Notification.Name("com.apple.screenIsUnlocked")

    static var isShowing: Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }

    /// 공개된 함수가 없어서 로그인 창이 쓰는 함수를 찾아 부른다. 찾지 못하면 false이다.
    static func show() -> Bool {
        guard let library = dlopen("/System/Library/PrivateFrameworks/login.framework/login", RTLD_LAZY),
              let symbol = dlsym(library, "SACLockScreenImmediate") else { return false }
        typealias Lock = @convention(c) () -> Int32
        return unsafeBitCast(symbol, to: Lock.self)() == 0
    }
}
