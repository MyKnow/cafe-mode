import AppKit
import LocalAuthentication
import LocalAuthenticationEmbeddedUI

/// 지문으로 주인을 확인한다. 시스템 창 대신 자리 비움 화면 안에 지문 그림을 넣어서, 받는 동안에도 화면이 걷히지 않는다.
@MainActor
final class Fingerprint {
    let view: NSView
    private let context = LAContext()

    /// 지문을 쓸 수 없는 맥이면 nil이다.
    init?() {
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return nil }
        view = LAAuthenticationView(context: context, controlSize: .regular)
    }

    /// 주인이 확인되면 true, 더는 지문을 쓸 수 없으면 false. view가 창에 들어간 다음에 불러야 한다.
    func waitForOwner(onStranger: () -> Void) async -> Bool {
        while !Task.isCancelled {
            do {
                if try await context.evaluatePolicy(
                    .deviceOwnerAuthenticationWithBiometrics, localizedReason: "자리 비움 화면 걷기"
                ) { return true }
            } catch LAError.authenticationFailed {
                onStranger()
            } catch LAError.biometryLockout, LAError.biometryNotAvailable, LAError.biometryNotEnrolled, LAError.invalidContext {
                return false
            } catch {
                // 다른 창이 잠깐 끼어든 경우라서 조금 뒤에 다시 받는다.
            }
            try? await Task.sleep(for: .seconds(1))
        }
        return false
    }

    func stop() {
        context.invalidate()
    }
}

/// 맥의 진짜 잠금 화면. 암호는 이 앱이 받지 않고 항상 여기서 받는다.
enum LockScreen {
    /// 공개된 함수가 없어서 로그인 창이 쓰는 함수를 찾아 부른다. 찾지 못하면 false이다.
    static func show() -> Bool {
        guard let library = dlopen("/System/Library/PrivateFrameworks/login.framework/login", RTLD_LAZY),
              let symbol = dlsym(library, "SACLockScreenImmediate") else { return false }
        typealias Lock = @convention(c) () -> Int32
        return unsafeBitCast(symbol, to: Lock.self)() == 0
    }

    static var isShowing: Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }

    static let locked = Notification.Name("com.apple.screenIsLocked")
    static let unlocked = Notification.Name("com.apple.screenIsUnlocked")
}
