import AppKit
import SwiftUI

/// 처음 켰을 때 보여 주는 안내. 무엇을 하는 앱인지, 얼굴로 여는 법, 아이콘이 어디 있는지를 차례로 알려 준다.
struct Guide: View {
    enum Step: Int { case eyes, face, icon }

    @ObservedObject var model: SettingsModel
    let screen: ScreenView
    let onTry: () -> Void
    let onDone: () -> Void
    @State var step = Step.eyes

    static let size = NSSize(width: 640, height: 540)

    /// 얼굴로 열 수 없는 맥에서는 그 단계를 건너뛴다.
    private var steps: [Step] { model.state.canUseFace ? [.eyes, .face, .icon] : [.eyes, .icon] }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Screen(view: screen).opacity(step == .icon ? 0 : 1).accessibilityHidden(true)
                if step == .icon { MenuBar().transition(.opacity) }
            }
            .frame(height: 330)
            VStack(spacing: 8) {
                Text(title).font(.system(size: 22, weight: .bold))
                Text(detail).font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                extra.padding(.top, 8)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 40).padding(.top, 22)
            footer
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Color(red: 0x12 / 255, green: 0x0C / 255, blue: 0x09 / 255))
        .onAppear { show(step) }
    }

    private var title: String {
        switch step {
        case .eyes: "자리를 비우면, 얘가 지켜봐요"
        case .face: "돌아오면 얼굴로 열려요"
        case .icon: "커피잔은 메뉴 막대에 있어요"
        }
    }

    private var detail: String {
        switch step {
        case .eyes: "화면을 가리고, 지나가는 사람을 눈으로 따라가요.\n위에서 마우스를 움직이거나 클릭해 보세요. 얼굴은 설정에서 바꿀 수 있어요."
        case .face: "사진이나 영상은 저장하지 않아요. 얼굴은 숫자로 바꿔 이 맥에만 둬요.\n주인 사진이나 닮은 가족에게도 열릴 수 있으니, 중요한 자료가 있으면 맥을 잠그세요."
        case .icon: "팬이 시끄러워지거나 이어폰이 끊기면 알려 드려요.\n자리 비우기와 음료 타이머는 커피잔을 눌러서 켜요."
        }
    }

    @ViewBuilder private var extra: some View {
        switch step {
        case .eyes: EmptyView()
        case .face:
            if model.state.hasFace {
                Label("얼굴을 등록했어요", systemImage: "checkmark.circle.fill").font(.system(size: 14, weight: .medium))
            } else {
                Button("얼굴 등록…") { model.do(.enroll) }
                    .buttonStyle(.borderedProminent).tint(Panel.coffee).controlSize(.large).keyboardShortcut(.defaultAction)
            }
        case .icon:
            Toggle("맥을 켤 때 자동 실행", isOn: Binding { model.state.opensAtLogin } set: { model.do(.login($0)) })
                .toggleStyle(.switch).tint(Panel.coffee)
        }
    }

    private var footer: some View {
        ZStack {
            HStack(spacing: 7) {
                ForEach(steps, id: \.self) { Circle().fill(.white.opacity($0 == step ? 0.9 : 0.25)).frame(width: 7, height: 7) }
            }
            .accessibilityElement()
            .accessibilityLabel("\(steps.count)단계 중 \((steps.firstIndex(of: step) ?? 0) + 1)단계")
            HStack {
                if step != .eyes { Button("이전") { move(-1) } }
                Spacer()
                if step == .icon { Button("30초만 체험하기", action: onTry) }
                if step == .face, !model.state.hasFace {
                    Button("나중에 하기") { move(1) }
                } else {
                    Button(step == .icon ? "커피잔 열어 보기" : "다음") { if step == .icon { onDone() } else { move(1) } }
                        .buttonStyle(.borderedProminent).tint(Panel.coffee).keyboardShortcut(.defaultAction)
                }
            }
            .controlSize(.large)
        }
        .padding(20)
    }

    private func move(_ by: Int) {
        guard let at = steps.firstIndex(of: step), steps.indices.contains(at + by) else { return }
        withAnimation(.easeInOut(duration: 0.25)) { step = steps[at + by] }
        show(step)
    }

    /// 얼굴 이야기를 할 때는 화면 속 얼굴도 주인을 반긴다.
    private func show(_ step: Step) { screen.tell(step == .face ? "welcome" : "reset") }

    private struct Screen: NSViewRepresentable {
        let view: ScreenView
        func makeNSView(context: Context) -> ScreenView { view }
        func updateNSView(_: ScreenView, context: Context) {}
    }

    /// 메뉴 막대에서 커피잔을 찾을 수 있게 그려 준다.
    private struct MenuBar: View {
        var body: some View {
            VStack(spacing: 14) {
                HStack(spacing: 18) {
                    Spacer()
                    Image(systemName: "cup.and.saucer.fill").foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(Panel.coffee))
                    ForEach(["wifi", "battery.75percent", "magnifyingglass", "switch.2"], id: \.self) { Image(systemName: $0) }
                    Text("오후 3:24").monospacedDigit()
                }
                .font(.system(size: 17)).foregroundStyle(.white.opacity(0.45))
                .padding(.horizontal, 20).frame(height: 46)
                .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
                HStack(spacing: 8) {
                    Image(systemName: "questionmark.circle")
                    Text("아이콘이 안 보이면 카페 모드 앱을 한 번 더 여세요")
                }
                .font(.system(size: 12)).foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 40)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .combine)
        }
    }
}

final class GuideWindow: NSWindow {
    init(model: SettingsModel, message: String, step: Guide.Step = .eyes, onTry: @escaping () -> Void, onDone: @escaping () -> Void) {
        super.init(contentRect: NSRect(origin: .zero, size: Guide.size), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        title = "카페 모드 시작하기"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        appearance = NSAppearance(named: .darkAqua)
        let screen = ScreenView(message: message, preview: true)
        screen.tell("setHint", false)
        let guide = Guide(model: model, screen: screen, onTry: onTry, onDone: onDone, step: step)
        // 제목 막대 밑까지 그림을 채운다.
        let content = NSHostingView(rootView: guide)
        content.safeAreaRegions = []
        contentView = content
        setContentSize(Guide.size)
        center()
    }
}
