import Foundation
import SwiftData

/// SwiftData 持久化的下载历史记录。
@Model
final class DownloadRecord {
    var title: String
    var authorName: String
    var platformRaw: String
    var qualityLabel: String
    var sourceURLString: String
    var thumbnailURLString: String?
    var fileSizeBytes: Int64
    var durationSeconds: Double?
    var savedToPhotos: Bool
    var completedAt: Date

    init(
        title: String,
        authorName: String,
        platform: Platform,
        qualityLabel: String,
        sourceURL: URL,
        thumbnailURL: URL?,
        fileSizeBytes: Int64,
        durationSeconds: Double?,
        savedToPhotos: Bool,
        completedAt: Date = Date()
    ) {
        self.title = title
        self.authorName = authorName
        self.platformRaw = platform.rawValue
        self.qualityLabel = qualityLabel
        self.sourceURLString = sourceURL.absoluteString
        self.thumbnailURLString = thumbnailURL?.absoluteString
        self.fileSizeBytes = fileSizeBytes
        self.durationSeconds = durationSeconds
        self.savedToPhotos = savedToPhotos
        self.completedAt = completedAt
    }

    var platform: Platform { Platform(rawValue: platformRaw) ?? .unknown }
    var sourceURL: URL? { URL(string: sourceURLString) }
    var thumbnailURL: URL? { thumbnailURLString.flatMap(URL.init(string:)) }
}
