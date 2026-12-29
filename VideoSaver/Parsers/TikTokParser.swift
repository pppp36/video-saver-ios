import Foundation

/// TikTok 解析器：使用官方公开 oEmbed 接口获取公开元数据。
/// oEmbed 不返回可直接下载的视频地址，因此结果为“仅元数据”。
struct TikTokParser: VideoParser {
    let platform: Platform = .tiktok
    private let client: NetworkClient

    init(client: NetworkClient = NetworkClient()) {
        self.client = client
    }

    func canParse(_ url: URL) -> Bool {
        LinkDetector.detectPlatform(for: url) == .tiktok
    }

    func parse(_ url: URL) async throws -> VideoInfo {
        var components = URLComponents(string: "https://www.tiktok.com/oembed")!
        components.queryItems = [URLQueryItem(name: "url", value: url.absoluteString)]
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 20

        let object: TikTokOEmbedResponse = try await client.fetchJSON(
            TikTokOEmbedResponse.self,
            request: request,
            platform: .tiktok,
            authHint: "TikTok oEmbed 无需令牌。"
        )
        return TikTokParser.makeVideoInfo(object, sourceURL: url)
    }

    static func makeVideoInfo(_ object: TikTokOEmbedResponse, sourceURL: URL) -> VideoInfo {
        let title = object.title?.trimmed.nonEmpty ?? "TikTok 视频"
        let author = object.authorName?.trimmed.nonEmpty ?? "未知作者"
        let handle = object.authorUniqueID?.trimmed.nonEmpty
        let thumbnail = object.thumbnailURL.flatMap(URL.init(string:)).map(normalizeHTTPS)
        return VideoInfo(
            platform: .tiktok,
            sourceURL: sourceURL,
            title: title,
            authorName: author,
            authorHandle: handle,
            thumbnailURL: thumbnail,
            durationSeconds: nil,
            assets: [],
            availability: .metadataOnly,
            notice: "TikTok 官方 oEmbed 仅提供公开元数据，不包含可直接下载的视频地址。本应用不会抓取网页或绕过平台保护。"
        )
    }

    static func normalizeHTTPS(_ url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        if components.scheme == "http" { components.scheme = "https" }
        return components.url ?? url
    }
}

struct TikTokOEmbedResponse: Decodable {
    let title: String?
    let authorName: String?
    let authorUniqueID: String?
    let authorURL: String?
    let thumbnailURL: String?
    let html: String?
    let width: Int?
    let height: Int?
    let providerName: String?

    enum CodingKeys: String, CodingKey {
        case title
        case authorName = "author_name"
        case authorUniqueID = "author_unique_id"
        case authorURL = "author_url"
        case thumbnailURL = "thumbnail_url"
        case html
        case width
        case height
        case providerName = "provider_name"
    }
}
