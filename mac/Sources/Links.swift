import AppKit

/// 앱에서 여는 주소. 누를 때 브라우저로 열 뿐이고, 앱은 인터넷에 연결하지 않는다.
enum Links {
    static let author = "MyKnow"
    static let short = "github.com/MyKnow/cafe-mode"
    static let home = URL(string: "https://github.com/MyKnow/cafe-mode")!
    /// 후원 방법이 바뀌어도 앱을 고치지 않도록 README의 안내로 보낸다.
    static let coffee = URL(string: "https://github.com/MyKnow/cafe-mode#%EC%BB%A4%ED%94%BC-%EC%82%AC-%EC%A3%BC%EA%B8%B0")!
}
