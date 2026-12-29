import Foundation

/// 解析结果统一数据模型：所有平台解析器都返回它。
struct VideoInfo: Codable, Identifiable, Equatable, Sendable {
    enum Availability: String, Codable, Sendable {
        /// 含可直接下载的视频地址。
        case downloadable
        /// 仅含公开元数据（封面、标题、作者），无授权下载地址。
        case metadataOnly
    }

    let id: UUID
    let platform: Platform
    let sourceURL: URL
    let title: String
    let authorName: String
    let authorHandle: String?
    let thumbnailURL: URL?
    let durationSeconds: Double?
    let assets: [VideoAsset]
    let availability: Availability
    /// 需要向用户展示的说明（例如“仅元数据”原因）。
    let notice: String?

    init(
        id: UUID = UUID(),
        platform: Platform,
        sourceURL: URL,
        title: String,
        authorName: String,
        authorHandle: String? = nil,
        thumbnailURL: URL? = nil,
        durationSeconds: Double? = nil,
        assets: [VideoAsset] = [],
        availability: Availability = .metadataOnly,
        notice: String? = nil
    ) {
        self.id = id
        self.platform = platform
        self.sourceURL = sourceURL
        self.title = title
        self.authorName = authorName
        self.authorHandle = authorHandle
        self.thumbnailURL = thumbnailURL
        self.durationSeconds = durationSeconds
        self.assets = assets
        self.availability = availability
        self.notice = notice
    }

    var downloadableAssets: [VideoAsset] {
        assets.filter { $0.url.scheme == "https" }
    }

    var isDownloadable: Bool { !downloadableAssets.isEmpty }

    /// 用于预览的地址：取清晰度/码率最高的可用项。
    var bestPreviewURL: URL? {
        downloadableAssets.sorted { a, b in
            if a.quality.rank != b.quality.rank { return a.quality.rank < b.quality.rank }
            return (a.bitrate ?? 0) < (b.bitrate ?? 0)
        }.last?.url
    }
}
