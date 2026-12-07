import SwiftUI

enum DSMColor {
    static let black = Color(hex: 0x0F0F0F)
    static let surface = Color(hex: 0x181818)
    static let surfaceElevated = Color(hex: 0x272727)
    static let red = Color(hex: 0xFF0000)
    static let white = Color.white
    static let gray = Color(hex: 0xAAAAAA)
    static let divider = Color(hex: 0x2A2A2A)
    static let greenBadge = Color(hex: 0x1E4620)
    static let greenText = Color(hex: 0x66BB6A)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
