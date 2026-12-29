import Foundation
import Observation

/// 内存中的单个下载任务。由 DownloadManager 创建并推进状态。
@MainActor
@Observable
final class DownloadTask: Identifiable {
    let id: UUID
    let videoID: UUID
    let title: String
    let authorName: String
    let platform: Platform
    let qualityLabel: String
    let thumbnailURL: URL?
    let sourceURL: URL
    let remoteURL: URL
    let fileExtension: String
    let headers: [String: String]
    let durationSeconds: Double?
    let createdAt: Date

    var state: DownloadState = .queued
    var progress: Double = 0
    var receivedBytes: Int64 = 0
    var totalBytes: Int64 = 0
    var speedBytesPerSecond: Double = 0
    var localFileURL: URL?
    var errorMessage: String?
    var savedToPhotos: Bool = false
    var completedAt: Date?

    init(
        id: UUID = UUID(),
        videoID: UUID,
        title: String,
        authorName: String,
        platform: Platform,
        qualityLabel: String,
        thumbnailURL: URL?,
        sourceURL: URL,
        remoteURL: URL,
        fileExtension: String = "mp4",
        headers: [String: String] = [:],
        durationSeconds: Double?,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.videoID = videoID
        self.title = title
        self.authorName = authorName
        self.platform = platform
        self.qualityLabel = qualityLabel
        self.thumbnailURL = thumbnailURL
        self.sourceURL = sourceURL
        self.remoteURL = remoteURL
        self.fileExtension = fileExtension
        self.headers = headers
        self.durationSeconds = durationSeconds
        self.createdAt = createdAt
    }

    var hasKnownTotal: Bool { totalBytes > 0 }

    var statusDetail: String {
        switch state {
        case .queued:
            return "等待下载开始…"
        case .downloading:
            let speed = Formatters.speed(speedBytesPerSecond)
            if hasKnownTotal {
                return "\(Formatters.fileSize(receivedBytes)) / \(Formatters.fileSize(totalBytes)) · \(speed)"
            }
            return "\(Formatters.fileSize(receivedBytes)) · \(speed)"
        case .completed:
            if savedToPhotos { return "已保存到相册" }
            return errorMessage ?? "已下载，未保存到相册"
        case .failed(let message):
            return message
        case .cancelled:
            return "已取消"
        }
    }
}
