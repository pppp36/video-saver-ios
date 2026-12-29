import SwiftUI

/// 应用徽标：渐变圆角方块 + 下载图标。
struct AppLogo: View {
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(LinearGradient(colors: [AppTheme.accent, AppTheme.accentSecondary],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            Image(systemName: "arrow.down.to.line")
                .font(.system(size: size * 0.44, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .shadow(color: AppTheme.accent.opacity(0.4), radius: size * 0.2, x: 0, y: size * 0.08)
        .accessibilityHidden(true)
    }
}
