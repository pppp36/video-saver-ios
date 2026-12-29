import Foundation

/// Instagram 解析器：先尝试公开嵌入页面 `/embed/captioned/` 提取视频地址（无需登录）；
/// 失败且配置了 Meta oEmbed 令牌时，回退为官方元数据（封面/标题/作者，无下载地址）。
struct InstagramParser: VideoParser {
    let platform: Platform = .instagram
    private let accessToken: String
    private let client: NetworkClient

    static let authHint = "Instagram 公开嵌入页解析失败。你也可以在「设置 → 解析授权」中填入 Meta oEmbed 访问令牌以获取公开元数据。"

    init(accessToken: String = "", client: NetworkClient = NetworkClient()) {
        self.accessToken = accessToken
        self.client = client
    }

    func canParse(_ url: URL) -> Bool {
        LinkDetector.detectPlatform(for: url) == .instagram
    }

    func parse(_ url: URL) async throws -> VideoInfo {
        guard let target = InstagramParser.shortcode(from: url) else {
            throw ParseError.invalidLink(platform: .instagram, reason: "无法从链接中识别 Instagram 帖子或 Reel 的短代码，请使用完整链接。")
        }

        // 1) 公开嵌入页面（无需令牌）
        if let info = try? await parseEmbed(kind: target.kind, code: target.code, original: url) {
            return info
        }

        // 2) 官方 oEmbed 元数据（需要令牌）
        let token = accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        if !token.isEmpty, let meta = try? await fetchOEmbed(url: url, token: token) {
            return InstagramParser.makeVideoInfo(meta, sourceURL: url)
        }

        throw ParseError.unavailable(
            platform: .instagram,
            reason: "Instagram 没有返回公开的视频地址。该内容可能是私密账号、需要登录，或为图文帖子。请确认链接指向公开的 Reel/视频后重试。"
        )
    }

    // MARK: - 网络

    private func parseEmbed(kind: String, code: String, original: URL) async throws -> VideoInfo {
        let embedURL = URL(string: "https://www.instagram.com/\(kind)/\(code)/embed/captioned/")!
        var request = URLRequest(url: embedURL)
        request.timeoutInterval = 20
        request.setValue(UserAgents.desktopChrome, forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("zh-CN,zh;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
        request.setValue("https://www.instagram.com/", forHTTPHeaderField: "Referer")
        let (data, response) = try await client.raw(request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let html = String(data: data, encoding: .utf8) else {
            throw ParseError.unavailable(platform: .instagram, reason: "Instagram 嵌入页面请求失败。")
        }
        return try InstagramParser.parseEmbedHTML(html, original: original)
    }

    private func fetchOEmbed(url: URL, token: String) async throws -> InstagramOEmbedResponse {
        var components = URLComponents(string: "https://graph.facebook.com/v23.0/instagram_oembed")!
        components.queryItems = [
            URLQueryItem(name: "url", value: url.absoluteString),
            URLQueryItem(name: "access_token", value: token),
            URLQueryItem(name: "omitscript", value: "true")
        ]
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 20
        let (data, response) = try await client.raw(request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw ParseError.unavailable(platform: .instagram, reason: "Instagram oEmbed 请求失败。")
        }
        return try JSONDecoder().decode(InstagramOEmbedResponse.self, from: data)
    }

    // MARK: - 纯解析逻辑（可单测）

    static func shortcode(from url: URL) -> (kind: String, code: String)? {
        let path = url.path
        guard let regex = try? NSRegularExpression(pattern: #"/(p|reel|reels|tv)/([A-Za-z0-9_-]{5,})"#) else { return nil }
        let ns = path as NSString
        guard let match = regex.firstMatch(in: path, options: [], range: NSRange(location: 0, length: ns.length)) else { return nil }
        let raw = ns.substring(with: match.range(at: 1)).lowercased()
        let kind = raw == "reels" ? "reel" : raw
        return (kind: kind, code: ns.substring(with: match.range(at: 2)))
    }

    static func parseEmbedHTML(_ html: String, original: URL) throws -> VideoInfo {
        guard let rawVideo = firstRegexGroup(in: html, pattern: #""video_url":"([^"]+)""#) else {
            throw ParseError.unavailable(platform: .instagram, reason: "Instagram 嵌入页面未包含视频地址。")
        }
        let videoString = HTMLSupport.unescapeJS(rawVideo)
        guard let videoURL = URL(string: videoString), let scheme = videoURL.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            throw ParseError.unavailable(platform: .instagram, reason: "Instagram 嵌入页面返回的视频地址无效。")
        }

        let thumbRaw = firstRegexGroup(in: html, pattern: #""display_url":"([^"]+)""#)
        let thumb = thumbRaw.flatMap { URL(string: HTMLSupport.unescapeJS($0)) }.map(HTMLSupport.upgradeHTTPS)

        var caption: String?
        if let marker = html.range(of: "\"edge_media_to_caption\"") {
            let tail = String(html[marker.lowerBound...])
            if let rawCaption = firstRegexGroup(in: tail, pattern: #""text":"((?:[^"\\]|\\.)*)""#) {
                caption = HTMLSupport.unescapeJS(rawCaption).trimmed.nonEmpty
            }
        }

        let username = firstRegexGroup(in: html, pattern: #""owner":\{"id":"[^"]*","username":"([^"]+)""#)
            ?? firstRegexGroup(in: html, pattern: #""username":"([^"]+)""#)

        let headers = ["User-Agent": UserAgents.desktopChrome, "Referer": "https://www.instagram.com/"]
        let asset = VideoAsset(
            quality: .fullHD1080,
            label: "原画",
            url: HTMLSupport.upgradeHTTPS(videoURL),
            fileExtension: "mp4",
            headers: headers
        )

        return VideoInfo(
            platform: .instagram,
            sourceURL: original,
            title: caption ?? "Instagram 视频",
            authorName: username ?? "Instagram 创作者",
            authorHandle: username,
            thumbnailURL: thumb,
            durationSeconds: nil,
            assets: [asset],
            availability: .downloadable,
            notice: "已通过 Instagram 公开嵌入页面解析，可直接保存视频。"
        )
    }

    private static func firstRegexGroup(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges > 1 else { return nil }
        return ns.substring(with: match.range(at: 1))
    }

    static func makeVideoInfo(_ object: InstagramOEmbedResponse, sourceURL: URL) -> VideoInfo {
        let title = object.title?.trimmed.nonEmpty ?? "Instagram 视频"
        let author = object.authorName?.trimmed.nonEmpty ?? "Instagram 创作者"
        let thumbnail = object.thumbnailURL.flatMap(URL.init(string:)).map(Self.normalizeHTTPS)
        return VideoInfo(
            platform: .instagram,
            sourceURL: sourceURL,
            title: title,
            authorName: author,
            thumbnailURL: thumbnail,
            durationSeconds: nil,
            assets: [],
            availability: .metadataOnly,
            notice: "Instagram 嵌入页暂时不可用，仅通过官方 oEmbed 获取公开元数据（无下载地址）。"
        )
    }

    static func normalizeHTTPS(_ url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        if components.scheme == "http" { components.scheme = "https" }
        return components.url ?? url
    }
}

struct InstagramOEmbedResponse: Decodable {
    let title: String?
    let authorName: String?
    let authorURL: String?
    let thumbnailURL: String?
    let providerName: String?

    enum CodingKeys: String, CodingKey {
        case title
        case authorName = "author_name"
        case authorURL = "author_url"
        case thumbnailURL = "thumbnail_url"
        case providerName = "provider_name"
    }
}

struct InstagramErrorEnvelope: Decodable {
    struct IGError: Decodable {
        let message: String?
        let code: Int?
        let type: String?
    }
    let error: IGError?

    var isAuthError: Bool {
        guard let error else { return false }
        if error.code == 190 { return true }
        return (error.type ?? "").lowercased().contains("oauth")
    }
}
