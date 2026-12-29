import Foundation

/// Instagram（Meta）解析器：仅使用官方 oEmbed 授权接口，返回公开元数据。
/// oEmbed 不提供可直接下载的视频地址，因此结果为“仅元数据”，不伪造解析成功。
struct InstagramParser: VideoParser {
    let platform: Platform = .instagram
    private let accessToken: String
    private let client: NetworkClient

    static let authHint = "Instagram 需要已授权的 Meta oEmbed 访问令牌。请在「设置 → 解析授权」中填入令牌（仅调用官方接口，不绕过登录或访问控制）。"

    init(accessToken: String, client: NetworkClient = NetworkClient()) {
        self.accessToken = accessToken
        self.client = client
    }

    func canParse(_ url: URL) -> Bool {
        LinkDetector.detectPlatform(for: url) == .instagram
    }

    func parse(_ url: URL) async throws -> VideoInfo {
        let token = accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            throw ParseError.authorizationRequired(platform: .instagram, hint: InstagramParser.authHint)
        }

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

        if status == 401 || status == 403 {
            throw ParseError.authorizationRequired(platform: .instagram, hint: "Instagram 访问令牌无效或已过期，请在「设置」中更新。")
        }
        if status == 404 {
            throw ParseError.unavailable(platform: .instagram, reason: "内容不存在、已删除或为私密内容。")
        }
        if !(200..<300).contains(status) {
            if let envelope = try? JSONDecoder().decode(InstagramErrorEnvelope.self, from: data) {
                if envelope.isAuthError {
                    throw ParseError.authorizationRequired(platform: .instagram, hint: "Instagram 访问令牌无效或已过期，请在「设置」中更新。")
                }
                if let message = envelope.error?.message {
                    throw ParseError.unavailable(platform: .instagram, reason: message)
                }
            }
            throw ParseError.unavailable(platform: .instagram, reason: "无法通过授权接口访问（HTTP \(status)）。")
        }

        guard let object = try? JSONDecoder().decode(InstagramOEmbedResponse.self, from: data) else {
            throw ParseError.invalidResponse(message: "服务返回了无法识别的数据。")
        }
        return InstagramParser.makeVideoInfo(object, sourceURL: url)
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
            notice: "Instagram oEmbed 仅返回公开元数据（封面、标题、作者），不包含可直接下载的视频地址。本应用不会绕过登录或 DRM。"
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
