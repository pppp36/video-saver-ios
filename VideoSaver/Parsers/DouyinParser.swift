import Foundation

/// 抖音解析器：读取公开分享页内嵌的 `_ROUTER_DATA`（必要时回退到 iesdouyin 公开 iteminfo 接口），
/// 提取无水印 mp4 地址。无需登录，不绕过任何访问控制或 DRM。
struct DouyinParser: VideoParser {
    let platform: Platform = .douyin
    private let client: NetworkClient

    init(client: NetworkClient = NetworkClient()) {
        self.client = client
    }

    func canParse(_ url: URL) -> Bool {
        LinkDetector.detectPlatform(for: url) == .douyin
    }

    func parse(_ url: URL) async throws -> VideoInfo {
        guard let awemeID = DouyinParser.awemeID(from: url) else {
            throw ParseError.invalidLink(platform: .douyin, reason: "无法从链接中识别抖音视频 ID，请复制完整的视频分享链接（如 https://v.douyin.com/xxxx/）重试。")
        }

        // 策略 1：公开分享页 HTML 内嵌的 window._ROUTER_DATA
        if let html = try? await fetchSharePage(awemeID: awemeID),
           let jsonText = HTMLSupport.routerDataJSON(from: html),
           let data = jsonText.data(using: .utf8),
           let info = try? DouyinParser.makeVideoInfo(fromJSON: data, sourceURL: url) {
            return info
        }

        // 策略 2：iesdouyin 公开 iteminfo 接口
        if let data = try? await fetchItemInfo(awemeID: awemeID),
           let info = try? DouyinParser.makeVideoInfo(fromJSON: data, sourceURL: url) {
            return info
        }

        throw ParseError.unavailable(
            platform: .douyin,
            reason: "抖音没有返回可用的视频数据。该视频可能已删除、仅好友可见，或平台要求登录/验证。请稍后重试或更换链接。"
        )
    }

    // MARK: - 网络

    private func fetchSharePage(awemeID: String) async throws -> String {
        let shareURL = URL(string: "https://www.iesdouyin.com/share/video/\(awemeID)/")!
        var request = URLRequest(url: shareURL)
        request.timeoutInterval = 20
        request.setValue(UserAgents.iPhoneSafari, forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.douyin.com/", forHTTPHeaderField: "Referer")
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
        let (data, response) = try await client.raw(request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw ParseError.network(message: "抖音分享页请求失败。")
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func fetchItemInfo(awemeID: String) async throws -> Data {
        var components = URLComponents(string: "https://www.iesdouyin.com/web/api/v2/aweme/iteminfo/")!
        components.queryItems = [URLQueryItem(name: "item_ids", value: awemeID)]
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 20
        request.setValue(UserAgents.iPhoneSafari, forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.iesdouyin.com/", forHTTPHeaderField: "Referer")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await client.raw(request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw ParseError.unavailable(platform: .douyin, reason: "抖音接口请求失败。")
        }
        return data
    }

    // MARK: - 纯解析逻辑（可单测）

    static func awemeID(from url: URL) -> String? {
        let absolute = url.absoluteString
        let patterns = [
            #"/video/(\d{8,})"#,
            #"/share/video/(\d{8,})"#,
            #"modal_id=(\d{8,})"#,
            #"/note/(\d{8,})"#
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let ns = absolute as NSString
            if let match = regex.firstMatch(in: absolute, options: [], range: NSRange(location: 0, length: ns.length)) {
                return ns.substring(with: match.range(at: 1))
            }
        }
        return nil
    }

    static func makeVideoInfo(fromJSON data: Data, sourceURL: URL) throws -> VideoInfo {
        guard let root = try? JSONSerialization.jsonObject(with: data) else {
            throw ParseError.invalidResponse(message: "抖音返回了无法解析的数据。")
        }
        guard let item = HTMLSupport.findVideoItem(in: root) else {
            throw ParseError.unavailable(platform: .douyin, reason: "未找到视频信息。该内容可能已删除或不可公开访问。")
        }
        return try makeVideoInfo(fromItem: item, sourceURL: sourceURL)
    }

    static func makeVideoInfo(fromItem item: [String: Any], sourceURL: URL) throws -> VideoInfo {
        let desc = (item["desc"] as? String)?.trimmed.nonEmpty ?? "抖音视频"
        let author = item["author"] as? [String: Any]
        let nickname = (author?["nickname"] as? String)?.trimmed.nonEmpty ?? "抖音创作者"
        let video = item["video"] as? [String: Any] ?? [:]
        let headers = ["User-Agent": UserAgents.iPhoneSafari, "Referer": "https://www.douyin.com/"]

        var assets: [VideoAsset] = []

        // 优先从多码率列表里取（通常包含 720p/1080p 等无水印源）
        if let bitRates = video["bit_rate"] as? [[String: Any]] {
            for entry in bitRates {
                guard let playAddr = entry["play_addr"] as? [String: Any],
                      let rawURL = HTMLSupport.firstURL(in: playAddr) else { continue }
                let finalURL = removeWatermark(rawURL)
                let gear = (entry["gear_name"] as? String) ?? ""
                let gearHeight = HTMLSupport.heightFromGear(gear)
                let height = gearHeight ?? (playAddr["height"] as? Int) ?? (video["height"] as? Int)
                let width = (playAddr["width"] as? Int) ?? (video["width"] as? Int)
                let shortSide = height.map { min($0, width ?? $0) }
                let quality = VideoAsset.classify(resolution: shortSide.map { (width: $0, height: $0) })
                let label = HTMLSupport.resolutionLabel(height: shortSide) ?? "原画"
                let size = (playAddr["data_size"] as? NSNumber)?.int64Value
                let bitrate = (entry["bit_rate"] as? NSNumber)?.intValue
                assets.append(VideoAsset(
                    quality: quality,
                    label: label,
                    url: finalURL,
                    fileExtension: "mp4",
                    fileSizeBytes: (size ?? 0) > 0 ? size : nil,
                    width: width,
                    height: height,
                    bitrate: bitrate,
                    headers: headers
                ))
            }
        }

        // 回退：主播放地址 / 备用编码地址
        if assets.isEmpty {
            for key in ["play_addr", "play_addr_h264", "play_addr_265", "download_addr"] {
                if let playAddr = video[key] as? [String: Any], let rawURL = HTMLSupport.firstURL(in: playAddr) {
                    let finalURL = removeWatermark(rawURL)
                    let urlHeight = HTMLSupport.heightFromPlayURL(finalURL)
                    let height = urlHeight ?? (playAddr["height"] as? Int) ?? (video["height"] as? Int)
                    let width = (playAddr["width"] as? Int) ?? (video["width"] as? Int)
                    let shortSide = height.map { h in width.map { min($0, h) } ?? h }
                    let quality = VideoAsset.classify(resolution: shortSide.map { (width: $0, height: $0) })
                    let label = HTMLSupport.resolutionLabel(height: shortSide) ?? "原画"
                    let size = (playAddr["data_size"] as? NSNumber)?.int64Value
                    assets.append(VideoAsset(
                        quality: quality,
                        label: label,
                        url: finalURL,
                        fileExtension: "mp4",
                        fileSizeBytes: (size ?? 0) > 0 ? size : nil,
                        width: width,
                        height: height,
                        headers: headers
                    ))
                    break
                }
            }
        }

        guard !assets.isEmpty else {
            throw ParseError.unavailable(platform: .douyin, reason: "抖音没有返回可下载的视频地址。该内容可能是图文，或平台限制了访问。")
        }
        assets = VideoAsset.dedupeKeepingBest(assets)

        let coverRaw = (video["cover"] as? [String: Any]).flatMap { HTMLSupport.firstURL(in: $0) }
            ?? (video["origin_cover"] as? [String: Any]).flatMap { HTMLSupport.firstURL(in: $0) }
        let durationMS = (video["duration"] as? NSNumber)?.doubleValue
        let duration = durationMS.map { $0 / 1000.0 }

        return VideoInfo(
            platform: .douyin,
            sourceURL: sourceURL,
            title: desc,
            authorName: nickname,
            thumbnailURL: coverRaw,
            durationSeconds: duration,
            assets: assets,
            availability: .downloadable,
            notice: "已通过抖音公开分享数据解析，可直接保存无水印视频。"
        )
    }

    /// 把带水印的 playwm 地址换成无水印的 play 地址（抖音 CDN 会自动重定向到无水印源）。
    static func removeWatermark(_ url: URL) -> URL {
        let raw = url.absoluteString
        if raw.contains("playwm") {
            let replaced = raw.replacingOccurrences(of: "playwm", with: "play")
            if let newURL = URL(string: replaced) { return newURL }
        }
        return url
    }
}
