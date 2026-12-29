import SwiftUI

/// 远程封面图，带渐变占位与失败回退。
struct RemoteThumbnail: View {
    let url: URL?
    var placeholderIcon: String = "photo"

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url, transaction: Transaction(animation: .easeInOut(duration: 0.25))) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    case .failure:
                        placeholder
                    case .empty:
                        ZStack {
                            Color.black.opacity(0.05)
                            ProgressView().tint(.white.opacity(0.7))
                        }
                    @unknown default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: [AppTheme.accent.opacity(0.35), AppTheme.accentSecondary.opacity(0.35)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: placeholderIcon)
                .font(.title2)
                .foregroundStyle(.white.opacity(0.8))
        }
    }
}
