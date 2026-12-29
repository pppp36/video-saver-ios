import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

/// 应用主题：颜色、圆角、背景。
enum AppTheme {
    static let accent = Color(hex: 0x7C5CFC)
    static let accentSecondary = Color(hex: 0x34C7FF)
    static let pink = Color(hex: 0xFF5FA2)

    static let glassCornerRadius: CGFloat = 26

    static func backgroundGradient(_ scheme: ColorScheme) -> LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [Color(hex: 0x0B0C12), Color(hex: 0x12131C), Color(hex: 0x16121F)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [Color(hex: 0xF6F7FB), Color(hex: 0xECEEF8), Color(hex: 0xE8E9F6)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Liquid Glass 背后的柔光背景，为玻璃材质提供采样内容。
struct LiquidBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            AppTheme.backgroundGradient(scheme)
            Circle()
                .fill(AppTheme.accent.opacity(scheme == .dark ? 0.30 : 0.28))
                .frame(width: 300, height: 300)
                .blur(radius: 110)
                .offset(x: -140, y: -260)
            Circle()
                .fill(AppTheme.pink.opacity(scheme == .dark ? 0.22 : 0.20))
                .frame(width: 260, height: 260)
                .blur(radius: 100)
                .offset(x: 150, y: 220)
            Circle()
                .fill(AppTheme.accentSecondary.opacity(scheme == .dark ? 0.18 : 0.16))
                .frame(width: 220, height: 220)
                .blur(radius: 90)
                .offset(x: 130, y: -300)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
