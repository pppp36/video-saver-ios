import SwiftUI

struct DownloadsView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var env = environment
        let tasks = env.downloads.tasks

        NavigationStack {
            Group {
                if tasks.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(tasks) { task in
                                DownloadRow(task: task)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 16)
                    }
                }
            }
            .background { LiquidBackground() }
            .navigationTitle("下载")
            .toolbar {
                if !tasks.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("清除已完成") {
                            env.downloads.clearFinished()
                        }
                        .font(.subheadline)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            AppLogo(size: 64)
            Text("暂无下载任务")
                .font(.headline)
            Text("在首页解析视频并点击「保存到相册」后，进度会显示在这里。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct DownloadRow: View {
    @Environment(AppEnvironment.self) private var environment
    let task: DownloadTask

    var body: some View {
        @Bindable var env = environment

        GlassCard(cornerRadius: 22) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    RemoteThumbnail(url: task.thumbnailURL, placeholderIcon: "video")
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    VStack(alignment: .leading, spacing: 4) {
                        Text(task.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(2)
                        HStack(spacing: 6) {
                            PlatformGlyph(platform: task.platform, size: 16)
                            Text(task.qualityLabel)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    statusIcon
                }

                if task.state.isActive {
                    progressSection
                } else {
                    Text(task.statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                actions(env)
            }
        }
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch task.state {
        case .completed:
            Image(systemName: task.savedToPhotos ? "checkmark.circle.fill" : "checkmark.circle")
                .foregroundStyle(.green)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        case .cancelled:
            Image(systemName: "xmark.circle")
                .foregroundStyle(.secondary)
        case .downloading:
            ProgressView().tint(AppTheme.accent)
        case .queued:
            Image(systemName: "clock")
                .foregroundStyle(.secondary)
        }
    }

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if task.hasKnownTotal {
                ProgressView(value: task.progress)
                    .tint(AppTheme.accent)
            } else {
                ProgressView()
                    .tint(AppTheme.accent)
            }
            HStack {
                Text(task.statusDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if task.hasKnownTotal {
                    Text("\(Int(task.progress * 100))%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func actions(_ env: AppEnvironment) -> some View {
        switch task.state {
        case .failed:
            Button {
                env.downloads.retry(task)
            } label: {
                Label("重试", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.glass)
            .tint(AppTheme.accent)
        case .downloading, .queued:
            Button {
                env.downloads.cancel(task)
            } label: {
                Label("取消", systemImage: "xmark")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.glass)
            .tint(.primary)
        case .completed:
            if !task.savedToPhotos {
                Button {
                    env.downloads.saveToPhotos(task)
                } label: {
                    Label("保存到相册", systemImage: "square.and.arrow.down")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.glassProminent)
                .tint(AppTheme.accent)
            }
        case .cancelled:
            Button {
                env.downloads.retry(task)
            } label: {
                Label("重试", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.glass)
            .tint(AppTheme.accent)
        }
    }
}
