import IOKit

/// 팬 하나의 분당 회전수
struct Fan: Equatable {
    var now: Double
    var slowest: Double
    var fastest: Double

    /// 가장 느릴 때가 0, 가장 빠를 때가 1이다. 멈춰 있으면 0이다.
    var effort: Double {
        guard fastest > slowest else { return 0 }
        return min(1, max(0, (now - slowest) / (fastest - slowest)))
    }
}

/// 맥의 센서 칩(AppleSMC)에서 팬 속도를 읽는다. 읽기만 하고 바꾸지 않으며, 관리자 권한이 필요 없다.
/// 애플이 공개한 방법이 아니어서 macOS가 바뀌면 읽지 못할 수 있다. 그때는 팬이 없는 맥처럼 다룬다.
final class FanReader {
    private var connection: io_connect_t = 0

    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return nil }
        // 맥북 에어처럼 팬이 없는 맥
        guard !read().isEmpty else { return nil }
    }

    deinit {
        if connection != 0 { IOServiceClose(connection) }
    }

    func read() -> [Fan] {
        let count = Int(value("FNum") ?? 0)
        guard (1...8).contains(count) else { return [] }
        return (0..<count).compactMap { n in
            guard let now = value("F\(n)Ac"), let slowest = value("F\(n)Mn"), let fastest = value("F\(n)Mx") else { return nil }
            return Fan(now: now, slowest: slowest, fastest: fastest)
        }
    }

    /// 주고받는 값은 80바이트이다. 0에 이름, 28에 크기, 32에 종류, 40에 결과, 42에 할 일, 48부터 값이 있다.
    private func value(_ name: String) -> Double? {
        let key = name.utf8.reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        guard let about = ask(key, size: 0, command: 9) else { return nil }
        let size = about.loadUnaligned(fromByteOffset: 28, as: UInt32.self)
        let type = about.loadUnaligned(fromByteOffset: 32, as: UInt32.self)
        guard let answer = ask(key, size: size, command: 5) else { return nil }
        // 종류가 'flt '이면 소수이고, 한 바이트이면 정수이다.
        if type == 0x666C_7420, size == 4 { return Double(answer.loadUnaligned(fromByteOffset: 48, as: Float.self)) }
        return size == 1 ? Double(answer[48]) : nil
    }

    private func ask(_ key: UInt32, size: UInt32, command: UInt8) -> [UInt8]? {
        var question = [UInt8](repeating: 0, count: 80), answer = question, length = 80
        question.withUnsafeMutableBytes {
            $0.storeBytes(of: key, toByteOffset: 0, as: UInt32.self)
            $0.storeBytes(of: size, toByteOffset: 28, as: UInt32.self)
            $0[42] = command
        }
        guard IOConnectCallStructMethod(connection, 2, question, 80, &answer, &length) == KERN_SUCCESS, answer[40] == 0 else { return nil }
        return answer
    }
}

private extension [UInt8] {
    func loadUnaligned<T: BitwiseCopyable>(fromByteOffset offset: Int, as type: T.Type) -> T {
        withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: type) }
    }
}
