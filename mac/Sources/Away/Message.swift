import Foundation

/// 자리 비움 화면에 띄우는 문구
enum Message {
    static let standard = "금방 돌아올게요"
    static let longest = 40

    /// 비워 두면 기본 문구를 쓴다.
    static func clean(_ text: String) -> String {
        let text = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(longest))
        return text.isEmpty ? standard : text
    }
}
