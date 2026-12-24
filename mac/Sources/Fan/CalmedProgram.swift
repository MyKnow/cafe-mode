import Foundation

/// 조용히 시켜 둔 프로그램. 느리지만 열이 적게 나는 코어에서만 돈다. 꺼지지 않고 느려지기만 한다.
struct CalmedProgram {
    let name: String
    /// 번호와 실행 파일. 되돌릴 때 같은 프로그램인지 알아보는 데 쓴다.
    private var files: [Int32: String] = [:]

    /// 하나도 느려지지 않았으면 nil이다.
    init?(_ program: BusyProgram) {
        name = program.name
        for pid in program.mine where Self.slow(pid, true) { files[pid] = Self.file(of: pid) }
        if files.isEmpty { return nil }
    }

    func restore() {
        // 그사이 꺼지고 번호를 다른 프로그램이 물려받았을 수 있다.
        for (pid, file) in files where Self.file(of: pid) == file { _ = Self.slow(pid, false) }
    }

    /// macOS의 taskpolicy -b 명령이 하는 일과 같다.
    private static func slow(_ pid: Int32, _ isSlow: Bool) -> Bool {
        setpriority(PRIO_DARWIN_PROCESS, id_t(pid), isSlow ? PRIO_DARWIN_BG : 0) == 0
    }

    private static func file(of pid: Int32) -> String {
        var name = [CChar](repeating: 0, count: 4096)
        return proc_pidpath(pid, &name, 4096) > 0 ? String(cString: name) : ""
    }
}
