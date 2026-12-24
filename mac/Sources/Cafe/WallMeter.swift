import Foundation
import IOKit

/// 맥이 콘센트에서 가져온 전기를 모두 더한 값(Wh). 어댑터에서 새는 것까지 맥이 어림한 값이다.
/// 애플이 뜻을 밝히지 않은 값이라, 순간 전력과 견주어 단위를 확인했다.
enum WallMeter {
    static func read() -> Double? {
        let battery = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard battery != 0 else { return nil }
        defer { IOObjectRelease(battery) }
        let data = IORegistryEntryCreateCFProperty(battery, "PowerTelemetryData" as CFString, nil, 0)?.takeRetainedValue() as? [String: Any]
        return (data?["AccumulatedWallEnergyEstimate"] as? NSNumber).map { $0.doubleValue / 1_000_000 }
    }
}
