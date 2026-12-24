import Foundation

/// CPU를 많이 쓰는 프로그램. 크롬처럼 여러 개로 나뉘어 도는 것은 하나로 묶는다.
struct BusyProgram: Equatable {
    var name: String
    /// 코어 하나를 다 쓰면 100이다.
    var cpu: Double
    /// 이 사용자가 켠 것들의 번호. 이것만 조용히 시킬 수 있다.
    var mine: [Int32]

    /// 지금 도는 프로그램을 모두 적은 글
    static func list() -> String {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-Axo", "pid=,uid=,pcpu=,comm="]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : ""
    }

    /// list()의 결과를 읽어 가장 바쁜 프로그램을 찾는다.
    static func busiest(in list: String, user: UInt32, except own: Int32, atLeast least: Double = 40) -> BusyProgram? {
        var programs: [String: BusyProgram] = [:]
        for line in list.split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
            guard parts.count == 4, let pid = Int32(parts[0]), let uid = UInt32(parts[1]), let cpu = Double(parts[2]), pid != own else { continue }
            let name = name(of: parts[3].trimmingCharacters(in: .whitespaces))
            var program = programs[name] ?? BusyProgram(name: name, cpu: 0, mine: [])
            program.cpu += cpu
            if uid == user { program.mine.append(pid) }
            programs[name] = program
        }
        return programs.values.filter { $0.cpu >= least }.max { $0.cpu < $1.cpu }
    }

    /// 앱 안에서 도는 것은 가장 바깥 앱의 이름으로 부른다.
    private static func name(of path: String) -> String {
        let parts = path.split(separator: "/")
        if let app = parts.first(where: { $0.hasSuffix(".app") }) { return String(app.dropLast(4)) }
        return parts.last.map(String.init) ?? path
    }
}
