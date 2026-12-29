import Foundation

/// TikTok 解析器：抓取视频公开页面，解析 `__UNIVERSAL_DATA_FOR_REHYDRATION__` 中的
/// `itemStruct.video`（bitrateInfo / playAddr / downloadAddr），提取无水印 mp4。
/// 页面不可用时回退到官方 oEmbed（仅元数据）。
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
        // 尽量使用带 /video/<id> 的规范化地址
        let target = canonicalURL(from: url)

        if let videoID = TikTokParser.videoID(from: target) {
            if let html = try? await fetchPage(target),
               let jsonText = HTMLSupport.scriptJSON(in: html, id: "__UNIVERSAL_DATA_FOR_REHYDRATION__"),
               let info = try? TikTokParser.makeVideoInfo(fromJSON: Data(jsonText.utf8), sourceURL: url, fallbackID: videoID) {
                return info
            }
        }

        // 回退：官方 oEmbed 元数据（无下载地址）
        if let meta = try? await fetchOEmbed(url) {
            return TikTokParser.makeVideoInfo(meta, sourceURL: url)
        }

        throw ParseError.unavailable(platform: .tiktok, reason: "TikTok 页面没有返回可用的视频数据（可能需要验证、登录，或该内容不可访问）。请稍后重试或更换链接。")
    }

    // MARK: - 网络

    private func fetchPage(_ url: URL) async throws -> String {
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue(UserAgents.desktopChrome, forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        request.setValue("https://www.tiktok.com/", forHTTPHeaderField: "Referer")
        let (data, response) = try await client.raw(request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw ParseError.unavailable(platform: .tiktok, reason: "TikTok 页面请求失败。")
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func fetchOEmbed(_ url: URL) async throws -> TikTokOEmbedResponse {
        var components = URLComponents(string: "https://www.tiktok.com/oembed")!
        components.queryItems = [URLQueryItem(name: "url", value: url.absoluteString)]
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 20
        return try await client.fetchJSON(
            TikTokOEmbedResponse.self,
            request: request,
            platform: .tiktok,
            authHint: "TikTok oEmbed 无需令牌。"
        )
    }

    // MARK: - 纯解析逻辑（可单测）

    static func videoID(from url: URL) -> String? {
        let absolute = url.absoluteString
        let patterns = [#"/video/(\d{6,})"#, #"video_id=(\d{6,})"#]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let ns = absolute as NSString
            if let match = regex.firstMatch(in: absolute, options: [], range: NSRange(location: 0, length: ns.length)) {
                return ns.substring(with: match.range(at: 1))
            }
        }
        return nil
    }

    private func canonicalURL(from url: URL) -> URL {
        if let id = TikTokParser.videoID(from: url) {
            // 已是 /video/<id> 形式则原样使用；否则拼一个通用地址
            if url.path.contains("/video/\(id)") { return url }
            return URL(string: "https://www.tiktok.com/@_/video/\(id)") ?? url
        }
        return url
    }

    static func makeVideoInfo(fromJSON data: Data, sourceURL: URL, fallbackID: String) throws -> VideoInfo {
        guard let root = try? JSONSerialization.jsonObject(with: data) else {
            throw ParseError.invalidResponse(message: "TikTok 返回了无法解析的数据。")
        }
        guard let item = HTMLSupport.findDictionary(in: root, key: "itemStruct") else {
            throw ParseError.unavailable(platform: .tiktok, reason: "TikTok 页面未包含视频详情（可能需要验证或该内容不可访问）。")
        }

        let video = item["video"] as? [String: Any] ?? [:]
        let author = item["author"] as? [String: Any]
        let desc = (item["desc"] as? String)?.trimmed.nonEmpty ?? "TikTok 视频"
        let nickname = (author?["nickname"] as? String)?.trimmed.nonEmpty ?? "TikTok 创作者"
        let uniqueId = (author?["uniqueId"] as? String)?.trimmed.nonEmpty
        let headers = ["User-Agent": UserAgents.desktopChrome, "Referer": "https://www.tiktok.com/"]

        var assets: [VideoAsset] = []

        if let bitrates = video["bitrateInfo"] as? [[String: Any]] {
            for entry in bitrates {
                guard let playAddr = entry["PlayAddr"] as? [[String: Any]] else { continue }
                var picked: URL?
                var pickedSize: Int64?
                for src in playAddr {
                    if let raw = src["Src"] as? String, let url = URL(string: raw) {
                        picked = HTMLSupport.upgradeHTTPS(url)
                        pickedSize = (src["DataSize"] as? NSNumber)?.int64Value
                        break
                    }
                }
                guard let url = picked else { continue }
                let gear = (entry["GearName"] as? String) ?? ""
                let gearHeight = HTMLSupport.heightFromGear(gear)
                let height = gearHeight ?? (video["height"] as? Int)
                let shortSide = height.map { $0 }
                let quality = VideoAsset.classify(resolution: shortSide.map { (width: $0, height: $0) })
                let label = HTMLSupport.resolutionLabel(height: shortSide) ?? "原画"
                let bitrate = (entry["Bitrate"] as? NSNumber)?.intValue
                assets.append(VideoAsset(
                    quality: quality,
                    label: label,
                    url: url,
                    fileExtension: "mp4",
                    fileSizeBytes: (pickedSize ?? 0) > 0 ? pickedSize : nil,
                    width: video["width"] as? Int,
                    height: height,
                    bitrate: bitrate,
                    headers: headers
                ))
            }
        }

        if assets.isEmpty {
            if let raw = video["playAddr"] as? String, let url = URL(string: raw) {
                assets.append(makeFallbackAsset(url: url, video: video, headers: headers))
            } else if let raw = video["downloadAddr"] as? String, let url = URL(string: raw) {
                assets.append(makeFallbackAsset(url: url, video: video, headers: headers))
            } else if let playAddr = video["playAddr"] as? [[String: Any]],
                      let src = playAddr.compactMap({ $0["Src"] as? String }).first,
                      let url = URL(string: src) {
                assets.append(makeFallbackAsset(url: url, video: video, headers: headers))
            }
        }

        guard !assets.isEmpty else {
            throw ParseError.unavailable(platform: .tiktok, reason: "TikTok 页面没有返回可下载的视频地址。")
        }
        assets = VideoAsset.dedupeKeepingBest(assets)

        let coverString = (video["cover"] as? String) ?? (video["originCover"] as? String) ?? (video["dynamicCover"] as? String)
        let cover = coverString.flatMap(URL.init(string:)).map(HTMLSupport.upgradeHTTPS)
        let duration = (video["duration"] as? NSNumber)?.doubleValue

        return VideoInfo(
            platform: .tiktok,
            sourceURL: sourceURL,
            title: desc,
            authorName: nickname,
            authorHandle: uniqueId,
            thumbnailURL: cover,
            durationSeconds: duration,
            assets: assets,
            availability: .downloadable,
            notice: "已通过 TikTok 公开页面解析，可直接保存视频。"
        )
    }

    private static func makeFallbackAsset(url: URL, video: [String: Any], headers: [String: String]) -> VideoAsset {
        let height = video["height"] as? Int
        let quality = VideoAsset.classify(resolution: height.map { (width: $0, height: $0) })
        let label = HTMLSupport.resolutionLabel(height: height) ?? "原画"
        return VideoAsset(
            quality: quality,
            label: label,
            url: HTMLSupport.upgradeHTTPS(url),
            fileExtension: "mp4",
            width: video["width"] as? Int,
            height: height,
            headers: headers
        )
    }

    // MARK: - 官方 oEmbed（元数据回退）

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
            notice: "TikTok 页面暂时不可用，仅能通过官方 oEmbed 获取公开元数据（无下载地址）。"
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
