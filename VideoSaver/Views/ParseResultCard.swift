import SwiftUI
import AVKit

/// 解析结果卡片：封面、标题、作者、预览、清晰度选项与保存按钮。
struct ParseResultCard: View {
    let info: VideoInfo
    @Binding var selectedAssetID: String?
    let onSave: (VideoAsset) -> Void

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                cover

                VStack(alignment: .leading, spacing: 6) {
                    Text(info.title)
                        .font(.headline)
                        .lineLimit(3)
                    HStack(spacing: 8) {
                        PlatformGlyph(platform: info.platform, size: 20)
                        Text(info.authorName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let handle = info.authorHandle {
                            Text("@\(handle)")
                                .font(.subheadline)
                                .foregroundStyle(.tertiary)
                        }
                        Spacer()
                        if let duration = Formatters.duration(info.durationSeconds) {
                            Label(duration, systemImage: "timer")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let notice = info.notice {
                    Label(notice, systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                if info.isDownloadable {
                    qualitySection
                    PrimaryButton(
                        title: "保存到相册",
                        systemImage: "square.and.arrow.down",
                        disabled: selectedAssetID == nil
                    ) {
                        if let asset = selectedAsset {
                            onSave(asset)
                        }
                    }
                } else {
                    Label("当前授权接口未提供可下载的视频资源", systemImage: "exclamationmark.shield")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var selectedAsset: VideoAsset? {
        info.downloadableAssets.first { $0.id == selectedAssetID } ?? info.downloadableAssets.first
    }

    private var cover: some View {
        ZStack(alignment: .bottomLeading) {
            if let previewURL = info.bestPreviewURL {
                VideoPreview(url: previewURL)
                    .frame(height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                RemoteThumbnail(url: info.thumbnailURL, placeholderIcon: "video")
                    .frame(height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

            LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            PlatformGlyph(platform: info.platform, size: 30)
                .padding(12)
        }
    }

    private var qualitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("清晰度")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(info.downloadableAssets) { asset in
                        let isSelected = asset.id == (selectedAssetID ?? info.downloadableAssets.first?.id)
                        Button {
                            selectedAssetID = asset.id
                        } label: {
                            HStack(spacing: 6) {
                                Text(asset.label)
                                    .font(.subheadline.weight(.semibold))
                                if let size = asset.fileSizeBytes, size > 0 {
                                    Text(Formatters.fileSize(size))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                        }
                        .buttonStyle(.glass)
                        .tint(isSelected ? AppTheme.accent : .primary)
                    }
                }
            }
        }
    }
}

/// 视频预览播放器（AVKit）。
private struct VideoPreview: View {
    let url: URL
    @State private var player = AVPlayer()

    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                player.replaceCurrentItem(with: AVPlayerItem(url: url))
                player.play()
            }
            .onDisappear {
                player.pause()
            }
    }
}
