import AppKit
import SwiftUI

extension NSColor {
    /// 0xRRGGBB
    convenience init(hex: Int) {
        self.init(srgbRed: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
    }

    /// 자리 비움 화면이 뜨기 전에 보이는 바탕. 안내 창의 바탕으로도 쓴다.
    static let night = NSColor(hex: 0x120C09)
}

extension Color {
    /// 단추와 스위치에 쓰는 커피색. 어두운 화면에서는 조금 밝다.
    static let coffee = Color(nsColor: NSColor(name: nil) { look in
        look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(srgbRed: 0.60, green: 0.39, blue: 0.24, alpha: 1) : NSColor(srgbRed: 0.48, green: 0.29, blue: 0.17, alpha: 1)
    })
}
