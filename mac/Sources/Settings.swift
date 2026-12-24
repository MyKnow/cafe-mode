import AppKit
import SwiftUI

/// 설정 창에 보여 줄 지금 값
struct SettingsState: Equatable {
    var message = Message.standard
    var buddy = BuddyChoice()
    var canUseFace = true
    var hasFace = false
    /// macOS가 바뀌어 못 쓰게 된 얼굴도 지울 수는 있어야 한다.
    var hasFaceFile = false
    /// 팬이나 내장 스피커가 없는 맥에서는 nil이고, 그 항목을 보여 주지 않는다.
    var fan: FanLevel?
    var fanNow = ""
    var guardsSpeaker: Bool?
    var reminder = 7200.0
    var opensAtLogin = false

    var faceHint: String {
        guard canUseFace else { return hasFaceFile ? "등록한 얼굴을 이 macOS에서는 쓸 수 없어요" : "이 macOS에서는 얼굴로 열 수 없어요" }
        return hasFace ? "돌아오면 얼굴로 열려요" : hasFaceFile ? "macOS가 바뀌어 다시 등록해야 해요" : "등록하면 돌아왔을 때 얼굴로 열려요"
    }
}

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

@MainActor
final class SettingsModel: ObservableObject {
    enum Action { case message(String), buddy(BuddyChoice), enroll, eraseFace, preview, fan(FanLevel), tryFan, speaker(Bool), reminder(Double), login(Bool), guide, home, coffee, quit }

    @Published private(set) var state: SettingsState
    private let read: () -> SettingsState
    private let act: (Action) -> Void

    init(read: @escaping () -> SettingsState, act: @escaping (Action) -> Void) {
        self.read = read
        self.act = act
        state = read()
    }

    func `do`(_ action: Action) {
        act(action)
        refresh()
    }

    func refresh() {
        let new = read()
        if new != state { state = new }
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    @State private var message: String
    @State private var asksToErase = false
    private var state: SettingsState { model.state }

    init(model: SettingsModel) {
        self.model = model
        _message = State(initialValue: model.state.message)
    }

    var body: some View {
        Form {
            Section("캐릭터") {
                BuddyPicker(choice: state.buddy) { model.do(.buddy($0)) }
            }
            Section("자리 비움 화면") {
                TextField("문구", text: $message, prompt: Text(Message.standard))
                    .onChange(of: message) { model.do(.message(message)) }
                LabeledContent {
                    if state.canUseFace { Button(state.hasFace ? "다시 등록…" : "얼굴 등록…") { model.do(.enroll) } }
                    if state.hasFaceFile { Button("지우기…") { asksToErase = true } }
                } label: { label("얼굴", state.faceHint) }
                LabeledContent("미리 보기") { Button("화면 보기") { model.do(.preview) } }
            }
            if let fan = state.fan {
                Section("팬 소음 알림") {
                    Picker(selection: Binding { fan } set: { model.do(.fan($0)) }) {
                        ForEach(FanLevel.allCases, id: \.self) { Text($0.title).tag($0) }
                    } label: { label("언제 알릴까요", state.fanNow) }
                    LabeledContent("미리 보기") { Button("알림 보기") { model.do(.tryFan) } }
                }
            }
            if let isOn = state.guardsSpeaker {
                Section("이어폰") {
                    Toggle(isOn: Binding { isOn } set: { model.do(.speaker($0)) }) {
                        label("이어폰 끊김 방지", "이어폰을 쓰는 동안 맥북 스피커를 막아 둬요")
                    }
                }
            }
            Section("카페 영수증") {
                Picker("음료 알림", selection: Binding { state.reminder } set: { model.do(.reminder($0)) }) {
                    ForEach(CafeTab.choices, id: \.seconds) { Text($0.title).tag($0.seconds) }
                }
            }
            Section("앱") {
                Toggle("맥을 켤 때 자동 실행", isOn: Binding { state.opensAtLogin } set: { model.do(.login($0)) })
                LabeledContent("처음 안내") { Button("다시 보기") { model.do(.guide) } }
                LabeledContent("만든 사람") { Button(Links.author) { model.do(.home) }.buttonStyle(.link) }
                LabeledContent {
                    Button("카페 모드 끝내기") { model.do(.quit) }
                    Button("커피 사 주기") { model.do(.coffee) }
                } label: { label("카페 모드", "버전 \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-")") }
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .tint(Panel.coffee)
        .frame(width: 460)
        .frame(minHeight: 360, idealHeight: 640, maxHeight: .infinity)
        .confirmationDialog("등록한 얼굴을 지울까요?", isPresented: $asksToErase) {
            Button("지우기", role: .destructive) { model.do(.eraseFace) }
            Button("취소", role: .cancel) {}
        } message: { Text("이제 자리 비움 화면은 지문이나 암호로만 열려요. 얼굴은 언제든 다시 등록할 수 있어요.") }
    }

    private func label(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail).font(.caption).foregroundStyle(.secondary).monospacedDigit()
        }
    }
}

/// 메뉴 막대에만 있는 앱은 ⌘C, ⌘V, ⌘W가 듣지 않는다. 이 창을 쓰는 동안에만 그 메뉴를 넣는다.
/// 자리 비움 화면에서 단축키로 빠져나갈 수 없도록 평소에는 비워 두고, 끝내기는 넣지 않는다.
final class SettingsWindow: NSWindow {
    private let model: SettingsModel
    private lazy var keys = Self.makeKeys()

    init(model: SettingsModel) {
        self.model = model
        super.init(contentRect: NSRect(x: 0, y: 0, width: 460, height: 640), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        title = "카페 모드 설정"
        isReleasedWhenClosed = false
        let content = NSHostingController(rootView: SettingsView(model: model))
        content.sizingOptions = [.minSize]
        contentViewController = content
        let room = (NSScreen.main?.visibleFrame.height ?? 800) - 60
        setContentSize(NSSize(width: 460, height: min(1010, room)))
        center()
    }

    override func becomeKey() {
        super.becomeKey()
        NSApp.mainMenu = keys
        model.refresh()
    }

    override func resignKey() {
        super.resignKey()
        if NSApp.mainMenu === keys { NSApp.mainMenu = nil }
    }

    private static func makeKeys() -> NSMenu {
        let edit = NSMenu(title: "편집"), window = NSMenu(title: "윈도우"), main = NSMenu()
        edit.addItem(withTitle: "실행 취소", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "실행 복귀", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "오려두기", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "복사하기", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "붙여넣기", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "전체 선택", action: #selector(NSText.selectAll), keyEquivalent: "a")
        window.addItem(withTitle: "닫기", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        for menu in [NSMenu(title: "카페 모드"), edit, window] { main.addItem(withTitle: menu.title, action: nil, keyEquivalent: "").submenu = menu }
        return main
    }
}
