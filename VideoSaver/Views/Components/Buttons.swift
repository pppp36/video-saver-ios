import SwiftUI

/// 主要操作按钮（玻璃高亮样式）。
struct PrimaryButton: View {
    let title: String
    var systemImage: String?
    var disabled: Bool = false
    var loading: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if loading {
                    ProgressView().tint(.white)
                } else if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .tint(AppTheme.accent)
        .disabled(disabled || loading)
    }
}

/// 次要操作按钮（普通玻璃样式）。
struct SecondaryButton: View {
    let title: String
    var systemImage: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage ?? "")
        }
        .buttonStyle(.glass)
        .controlSize(.regular)
        .tint(.primary)
    }
}
