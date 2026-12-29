import Foundation

/// X（Twitter）解析器：仅使用官方 X API v2 的 GET /2/tweets/{id}，需要用户自己的 Bearer Token。
/// 从返回的媒体变体中提取 https 的 MP4 地址，作为可下载资源。
struct XParser: VideoParser {
    let platform: Platform = .x
    private let bearerToken: String
    private let client: NetworkClient

    static let authHint = "X 需要你的官方 API v2 Bearer Token。请在「设置 → 解析授权」中填入令牌；令牌必须由你本人从 X Developer Portal 申请。本应用仅调用官方接口，不抓取网页、不绕过登录或访问控制。"

    init(bearerToken: String, client: NetworkClient = NetworkClient()) {
        self.bearerToken = bearerToken
        self.client = client
    }

    func canParse(_ url: URL) -> Bool {
        LinkDetector.detectPlatform(for: url) == .x
    }

    func parse(_ url: URL) async throws -> VideoInfo {
        let token = bearerToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            throw ParseError.authorizationRequired(platform: .x, hint: XParser.authHint)
        }
        guard let tweetID = XParser.tweetID(from: url) else {
            throw ParseError.invalidLink(platform: .x, reason: "无法从链接中提取帖子 ID，请提供完整的 x.com 状态链接。")
        }

        var components = URLComponents(string: "https://api.x.com/2/tweets/\(tweetID)")!
        components.queryItems = [
            URLQueryItem(name: "expansions", value: "attachments.media_keys,author_id"),
            URLQueryItem(name: "media.fields", value: "preview_image_url,url,duration_ms,width,height,variants,type,alt_text"),
            URLQueryItem(name: "tweet.fields", value: "created_at,text,note_tweet,attachments"),
            URLQueryItem(name: "user.fields", value: "name,username,profile_image_url")
        ]
        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 20

        let response: XAPIResponse = try await client.fetchJSON(
            XAPIResponse.self,
            request: request,
            platform: .x,
            authHint: XParser.authHint
        )
        return try XParser.makeVideoInfo(response, sourceURL: url)
    }

    static func tweetID(from url: URL) -> String? {
        let path = url.path
        // 支持 /user/status/123、/i/status/123、/statuses/123
        let pattern = #"/status(?:es)?/([0-9]+)"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let ns = path as NSString
            let range = NSRange(location: 0, length: ns.length)
            if let match = regex.firstMatch(in: path, options: [], range: range) {
                return ns.substring(with: match.range(at: 1))
            }
        }
        let parts = path.split(separator: "/")
        if let statusIndex = parts.firstIndex(where: { $0 == "status" || $0 == "statuses" }),
           statusIndex + 1 < parts.count {
            return String(parts[statusIndex + 1])
        }
        return nil
    }

    static func makeVideoInfo(_ response: XAPIResponse, sourceURL: URL) throws -> VideoInfo {
        guard response.data != nil else {
            let detail = response.errors?.first?.detail ?? "无法读取该帖子。"
            throw ParseError.unavailable(platform: .x, reason: detail)
        }
        guard let tweet = response.data else {
            throw ParseError.unavailable(platform: .x, reason: "该帖子不可用。")
        }

        let media = response.includes?.media ?? []
        let users = response.includes?.users ?? []

        guard let videoMedia = media.first(where: { mediaItem in
            let type = mediaItem.type ?? ""
            return (type == "video" || type == "animated_gif") && !(mediaItem.variants ?? []).isEmpty
        }) else {
            throw ParseError.unavailable(platform: .x, reason: "该帖子不包含可下载的视频（可能是纯图片或受保护内容）。")
        }

        var assets: [VideoAsset] = []
        for variant in videoMedia.variants ?? [] {
            guard let contentType = variant.contentType, contentType == "video/mp4",
                  let urlString = variant.url,
                  let url = URL(string: urlString),
                  url.scheme == "https" else { continue }

            let resolution = VideoAsset.resolution(from: urlString)
            let quality = VideoAsset.classify(resolution: resolution)
            let label = VideoAsset.label(resolution: resolution, bitrate: variant.bitrate)
            assets.append(VideoAsset(
                quality: quality,
                label: label,
                url: url,
                fileExtension: "mp4",
                width: resolution?.width,
                height: resolution?.height,
                bitrate: variant.bitrate
            ))
        }

        guard !assets.isEmpty else {
            throw ParseError.unavailable(platform: .x, reason: "该帖子没有可用的 https MP4 资源。")
        }
        assets = VideoAsset.dedupeKeepingBest(assets)

        let title = (tweet.noteTweet?.text ?? tweet.text ?? "X 视频").trimmed
        let author = users.first { $0.id == tweet.authorID }
        let authorName = author?.name ?? "未知作者"
        let handle = author?.username
        let thumbnail = (videoMedia.previewImageURL ?? videoMedia.url)
            .flatMap(URL.init(string:))
            .map(normalizeHTTPS)
        let duration = videoMedia.durationMS.map { Double($0) / 1000.0 }

        return VideoInfo(
            platform: .x,
            sourceURL: sourceURL,
            title: title,
            authorName: authorName,
            authorHandle: handle,
            thumbnailURL: thumbnail,
            durationSeconds: duration,
            assets: assets,
            availability: .downloadable,
            notice: "通过 X 官方 API v2 解析。"
        )
    }

    static func normalizeHTTPS(_ url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        if components.scheme == "http" { components.scheme = "https" }
        return components.url ?? url
    }
}

// MARK: - X API v2 响应模型（与官方字段一一对应，snake_case 直接匹配）

struct XAPIResponse: Decodable {
    struct Tweet: Decodable {
        let id: String
        let text: String?
        let noteTweet: NoteTweet?
        let attachments: Attachments?
        let authorID: String?

        enum CodingKeys: String, CodingKey {
            case id, text
            case noteTweet = "note_tweet"
            case attachments
            case authorID = "author_id"
        }

        struct NoteTweet: Decodable {
            let text: String
        }

        struct Attachments: Decodable {
            let mediaKeys: [String]?

            enum CodingKeys: String, CodingKey {
                case mediaKeys = "media_keys"
            }
        }
    }

    struct Media: Decodable {
        let mediaKey: String?
        let type: String?
        let url: String?
        let previewImageURL: String?
        let durationMS: Int?
        let width: Int?
        let height: Int?
        let variants: [Variant]?

        enum CodingKeys: String, CodingKey {
            case mediaKey = "media_key"
            case type, url
            case previewImageURL = "preview_image_url"
            case durationMS = "duration_ms"
            case width, height, variants
        }

        struct Variant: Decodable {
            let bitrate: Int?
            let contentType: String?
            let url: String?

            enum CodingKeys: String, CodingKey {
                case bitrate = "bit_rate"
                case contentType = "content_type"
                case url
            }
        }
    }

    struct User: Decodable {
        let id: String
        let name: String?
        let username: String?
        let profileImageURL: String?

        enum CodingKeys: String, CodingKey {
            case id, name, username
            case profileImageURL = "profile_image_url"
        }
    }

    struct APIError: Decodable {
        let detail: String?
        let title: String?
    }

    struct Includes: Decodable {
        let media: [Media]?
        let users: [User]?
    }

    let data: Tweet?
    let includes: Includes?
    let errors: [APIError]?
}
