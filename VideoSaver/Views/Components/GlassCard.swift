import SwiftUI

/// 液态玻璃卡片容器。
struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = AppTheme.glassCornerRadius
    var interactive: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(
                interactive ? .regular.interactive() : .regular,
                in: .rect(cornerRadius: cornerRadius)
            )
    }
}
