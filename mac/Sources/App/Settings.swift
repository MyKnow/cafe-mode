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
    /// 알림에서 괜찮다고 해서 올려 둔 기준(0~1)
    var fanRaised: Double?
    var fanNow = ""
    var guardsSpeaker: Bool?
    var reminder = 7200.0
    var opensAtLogin = false

    var faceHint: String {
        guard canUseFace else { return hasFaceFile ? "등록한 얼굴을 이 macOS에서는 쓸 수 없어요" : "이 macOS에서는 얼굴로 열 수 없어요" }
        if hasFace { return "돌아오면 얼굴로 열려요" }
        return hasFaceFile ? "macOS가 바뀌어 다시 등록해야 해요" : "등록하면 돌아왔을 때 얼굴로 열려요"
    }
}

struct SettingsView: View {
    @ObservedObject var model: Model<SettingsState>
    @State private var message: String
    @State private var asksToErase = false
    private var state: SettingsState { model.state }
    private static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"

    init(model: Model<SettingsState>) {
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
                    Picker(selection: Binding { fan } set: { model.do(.fanLevel($0)) }) {
                        ForEach(FanLevel.allCases, id: \.self) { Text($0.title).tag($0) }
                    } label: { label("언제 알릴까요", state.fanNow) }
                    if let raised = state.fanRaised {
                        LabeledContent { Button("처음대로") { model.do(.resetFan) } } label: {
                            label("올려 둔 기준", "괜찮다고 하셔서, 팬 속도가 \(Int((raised * 100).rounded()))%를 넘으면 알려요")
                        }
                    }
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
                } label: { label("카페 모드", "버전 \(Self.version)") }
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .tint(Color.coffee)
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
