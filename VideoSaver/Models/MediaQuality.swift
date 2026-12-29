import Foundation

/// 视频清晰度档位，用于排序与展示。
enum MediaQuality: String, Codable, CaseIterable, Sendable {
    case uhd4K
    case fullHD1080
    case hd720
    case sd480
    case sd360
    case unknown

    var rank: Int {
        switch self {
        case .uhd4K: return 6
        case .fullHD1080: return 5
        case .hd720: return 4
        case .sd480: return 3
        case .sd360: return 2
        case .unknown: return 1
        }
    }

    var label: String {
        switch self {
        case .uhd4K: return "4K"
        case .fullHD1080: return "1080p"
        case .hd720: return "720p"
        case .sd480: return "480p"
        case .sd360: return "360p"
        case .unknown: return "标清"
        }
    }
}

/// 一个可下载的视频资源（清晰度变体）。
struct VideoAsset: Codable, Identifiable, Equatable, Hashable, Sendable {
    let id: String
    let quality: MediaQuality
    let label: String
    let url: URL
    let fileExtension: String
    let fileSizeBytes: Int64?
    let width: Int?
    let height: Int?
    let bitrate: Int?
    /// 下载时可能需要附加的请求头（例如鉴权）。仅本地使用，不参与视频预览。
    let headers: [String: String]

    init(
        id: String? = nil,
        quality: MediaQuality,
        label: String,
        url: URL,
        fileExtension: String = "mp4",
        fileSizeBytes: Int64? = nil,
        width: Int? = nil,
        height: Int? = nil,
        bitrate: Int? = nil,
        headers: [String: String] = [:]
    ) {
        self.id = id ?? url.absoluteString
        self.quality = quality
        self.label = label
        self.url = url
        self.fileExtension = fileExtension
        self.fileSizeBytes = fileSizeBytes
        self.width = width
        self.height = height
        self.bitrate = bitrate
        self.headers = headers
    }

    /// 从视频地址中解析分辨率（如 `.../1080x1920/...`）。
    static func resolution(from urlString: String) -> (width: Int, height: Int)? {
        let pattern = #"(?<![0-9])([0-9]{2,4})x([0-9]{2,4})(?![0-9])"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = urlString as NSString
        let range = NSRange(location: 0, length: ns.length)
        guard let match = regex.firstMatch(in: urlString, options: [], range: range) else { return nil }
        guard let w = Int(ns.substring(with: match.range(at: 1))),
              let h = Int(ns.substring(with: match.range(at: 2))) else { return nil }
        return (width: w, height: h)
    }

    static func classify(resolution: (width: Int, height: Int)?) -> MediaQuality {
        guard let resolution else { return .unknown }
        let shortSide = min(resolution.width, resolution.height)
        switch shortSide {
        case 2160...: return .uhd4K
        case 1080..<2160: return .fullHD1080
        case 720..<1080: return .hd720
        case 480..<720: return .sd480
        case 360..<480: return .sd360
        default: return .unknown
        }
    }

    static func label(resolution: (width: Int, height: Int)?, bitrate: Int?) -> String {
        if let resolution {
            let shortSide = min(resolution.width, resolution.height)
            if shortSide >= 2160 { return "4K" }
            return "\(shortSide)p"
        }
        if let bitrate, bitrate > 0 { return "\(bitrate / 1000) kbps" }
        return "MP4"
    }

    /// 每个分辨率保留码率最高的一条，返回按清晰度降序排列的结果。
    static func dedupeKeepingBest(_ assets: [VideoAsset]) -> [VideoAsset] {
        var best: [Int: VideoAsset] = [:]
        for asset in assets {
            let key = asset.height ?? -1
            if let existing = best[key] {
                if (asset.bitrate ?? 0) > (existing.bitrate ?? 0) { best[key] = asset }
            } else {
                best[key] = asset
            }
        }
        return best.values.sorted { a, b in
            if a.quality.rank != b.quality.rank { return a.quality.rank > b.quality.rank }
            return (a.bitrate ?? 0) > (b.bitrate ?? 0)
        }
    }
}
