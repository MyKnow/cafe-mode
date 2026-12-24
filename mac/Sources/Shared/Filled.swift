import SwiftUI

/// 커피색으로 채운 단추. 쓰던 앱이 따로 있어도 회색으로 바래지 않는다.
struct Filled<Outline: Shape>: ButtonStyle {
    let shape: Outline

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .background(shape.fill(Color.coffee))
            .brightness(configuration.isPressed ? -0.08 : 0)
    }
}
