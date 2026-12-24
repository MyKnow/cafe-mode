import AppKit
import LocalAuthentication
import LocalAuthenticationEmbeddedUI

@MainActor
enum Owner {
    /// 시스템 창으로 주인인지 묻는다. 지문이 안 되면 맥의 암호 창이 뜬다.
    static func confirm(_ reason: String) async -> Bool {
        (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) == true
    }
}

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
