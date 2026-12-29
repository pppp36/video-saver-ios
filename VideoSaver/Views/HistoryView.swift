import SwiftUI

struct HistoryView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var env = environment
        let records = env.history.records

        NavigationStack {
            Group {
                if records.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(records) { record in
                            HistoryRow(record: record)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        env.history.delete(record)
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background { LiquidBackground() }
                }
            }
            .navigationTitle("历史")
            .toolbar {
                if !records.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("清空", role: .destructive) {
                            env.history.deleteAll()
                        }
                        .font(.subheadline)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 48))
                .foregroundStyle(AppTheme.accent)
            Text("暂无下载历史")
                .font(.headline)
            Text("已完成的下载会记录在这里。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct HistoryRow: View {
    let record: DownloadRecord

    var body: some View {
        GlassCard(cornerRadius: 20) {
            HStack(spacing: 12) {
                RemoteThumbnail(url: record.thumbnailURL, placeholderIcon: "video")
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(record.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                    HStack(spacing: 6) {
                        PlatformGlyph(platform: record.platform, size: 16)
                        Text(record.qualityLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("·")
                            .foregroundStyle(.tertiary)
                        Text(Formatters.fileSize(record.fileSizeBytes))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text(record.completedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                Image(systemName: record.savedToPhotos ? "checkmark.circle.fill" : "checkmark.circle")
                    .foregroundStyle(record.savedToPhotos ? Color.green : Color.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
