import AppKit
import SwiftUI

/// 영수증 종이
struct Receipt: View {
    let visit: Visit
    let now: Date

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "cup.and.saucer.fill").font(.system(size: 26))
            Text("카페 영수증").font(.system(size: 20, weight: .bold))
            Text(visit.startedAt.formatted(.dateTime.locale(Locale(identifier: "ko_KR")).year().month().day().hour().minute()))
                .font(.system(size: 11)).foregroundStyle(.black.opacity(0.6))
            line
            row("머문 시간", Words.time(now.timeIntervalSince(visit.startedAt)))
            row("음료", "\(visit.drinks.count)잔")
            row("콘센트로 쓴 전기", visit.wattHours.map { String(format: "%.1fWh", $0) } ?? "재지 못함")
            line
            HStack(alignment: .firstTextBaseline) {
                Text("전기요금").font(.system(size: 15, weight: .bold))
                Spacer()
                Text(visit.won.map(Words.won) ?? "-").font(.system(size: 24, weight: .heavy)).monospacedDigit()
            }
            if let left = Words.coffee(visit, at: now) {
                Text("4,500원짜리 커피 한 잔 값이면\n이 맥을 \(left) 더 쓸 수 있어요")
                    .font(.system(size: 12, weight: .medium)).multilineTextAlignment(.center).padding(.top, 4)
            }
            line
            Text("1kWh에 \(Int(Visit.wonPerKWh))원으로 어림했어요\n카페 모드 · \(Links.short)")
                .font(.system(size: 10)).multilineTextAlignment(.center).foregroundStyle(.black.opacity(0.55))
        }
        .foregroundStyle(.black)
        .padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 30)
        // 창이 낮아도 글이 잘리지 않게 한다.
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 290)
        .background(Color(red: 0.99, green: 0.98, blue: 0.95))
        .clipShape(Torn())
    }

    /// 다른 앱에 붙여 넣을 그림
    @MainActor var picture: NSImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3
        return renderer.nsImage
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack { Text(name); Spacer(); Text(value).monospacedDigit() }.font(.system(size: 13))
    }

    private var line: some View {
        Line().stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3])).foregroundStyle(.black.opacity(0.4)).frame(height: 1).padding(.vertical, 3)
    }

    private struct Line: Shape {
        func path(in box: CGRect) -> Path { Path { $0.move(to: box.origin); $0.addLine(to: CGPoint(x: box.maxX, y: box.minY)) } }
    }

    /// 아래쪽을 톱니처럼 뜯은 모양
    private struct Torn: Shape {
        func path(in box: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: box.minX, y: box.minY))
                path.addLine(to: CGPoint(x: box.maxX, y: box.minY))
                let teeth = 29, step = box.width / CGFloat(teeth)
                for n in 0...teeth * 2 { path.addLine(to: CGPoint(x: box.maxX - CGFloat(n) * step / 2, y: box.maxY - (n % 2 == 0 ? 7 : 0))) }
                path.closeSubpath()
            }
        }
    }
}
