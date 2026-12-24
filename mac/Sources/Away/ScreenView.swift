import WebKit

/// 맥과 윈도우가 같이 쓸 자리 비움 화면(screen 폴더)을 보여 준다.
final class ScreenView: WKWebView, WKNavigationDelegate {
    private var ready = false
    private var waiting: [() -> Void] = []

    init(message: String, preview: Bool = false) {
        super.init(frame: .zero, configuration: WKWebViewConfiguration())
        navigationDelegate = self
        setValue(false, forKey: "drawsBackground")
        tell("setMessage", message)
        tell("setCharacter", BuddyChoice.current.pick())
        guard let folder = Bundle.main.resourceURL?.appending(path: "screen", directoryHint: .isDirectory) else { return }
        var page = folder.appending(path: "index.html")
        if preview { page.append(queryItems: [URLQueryItem(name: "preview", value: "1")]) }
        loadFileURL(page, allowingReadAccessTo: folder)
    }

    required init?(coder: NSCoder) { nil }

    /// screen.js의 window.cafe에 있는 함수를 부른다. 아직 불러오는 중이면 끝난 뒤에 차례로 부른다.
    func tell(_ function: String, _ value: Any? = nil) {
        let send = { [weak self] in
            self?.callAsyncJavaScript(
                "cafe.\(function)(\(value == nil ? "" : "value"))",
                arguments: value.map { ["value": $0] } ?? [:], in: nil, in: .page
            )
            return
        }
        if ready { send() } else { waiting.append(send) }
    }

    func webView(_: WKWebView, didFinish _: WKNavigation!) {
        ready = true
        waiting.forEach { $0() }
        waiting = []
    }

    func webViewWebContentProcessDidTerminate(_: WKWebView) {
        ready = false
        reload()
    }
}
