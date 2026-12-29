import SwiftUI

/// 平台品牌徽标（渐变圆角方块）。
struct PlatformGlyph: View {
    let platform: Platform
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(platform.gradient)
            if platform == .x {
                Text("X")
                    .font(.system(size: size * 0.46, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
            } else {
                Image(systemName: platform.symbolName)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: platform.glowColor.opacity(0.30), radius: size * 0.18, x: 0, y: size * 0.08)
        .accessibilityHidden(true)
    }
}
