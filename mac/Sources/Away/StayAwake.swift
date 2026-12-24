import Foundation
import IOKit.pwr_mgt

/// 들고 있는 동안 화면이 저절로 꺼지지 않는다. 화면이 꺼지면 맥 설정에 따라 잠겨 버리기 때문이다.
final class StayAwake {
    private var id = IOPMAssertionID(0)

    init(_ reason: String) {
        IOPMAssertionCreateWithName(
            kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason as CFString, &id
        )
    }

    deinit {
        if id != 0 { IOPMAssertionRelease(id) }
    }
}
