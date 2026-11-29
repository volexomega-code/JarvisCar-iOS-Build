import SwiftUI

public enum JarvisTheme {
    public static let background = Color(hex: 0x0B0F0D)
    public static let surface = Color(hex: 0x141A17)
    public static let surfaceActive = Color(hex: 0x18251F)
    public static let border = Color(hex: 0x25332C)
    public static let mint = Color(hex: 0x79E8B2)
    public static let textPrimary = Color(hex: 0xF2F6F3)
    public static let textSecondary = Color(hex: 0xA3B1A8)
    public static let warning = Color(hex: 0xF59E0B)
}

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
