import Foundation

/// 链接识别与平台分类。纯函数、无副作用，便于单元测试。
enum LinkDetector {

    private static let schemeRegex = try! NSRegularExpression(
        pattern: #"(?i)(?:https?://)?(?:[a-z0-9-]+\.)+(?:com|be|tv|co|link|app|me|net|org)(?:/[^\s，。！？、）)】>“”"]*)?"#
    )

    /// 从任意文本中提取第一个可用的 http(s) 链接。支持“无 scheme”的分享链接。
    static func extractURL(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1) 整段就是链接。
        if let url = URL(string: trimmed),
           let scheme = url.scheme?.lowercased(),
           (scheme == "http" || scheme == "https"),
           url.host != nil {
            return normalize(url)
        }

        // 2) 用系统数据检测器。
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        if let detector {
            let matches = detector.matches(in: trimmed, options: [], range: range)
            for match in matches {
                if let url = match.url,
                   let scheme = url.scheme?.lowercased(),
                   (scheme == "http" || scheme == "https") {
                    return normalize(url)
                }
            }
        }

        // 3) 兜底：正则匹配并补全 scheme（如 "vm.tiktok.com/xxx"）。
        let ns = trimmed as NSString
        let full = NSRange(location: 0, length: ns.length)
        guard let match = schemeRegex.firstMatch(in: trimmed, options: [], range: full),
              let r = Range(match.range, in: trimmed) else { return nil }
        var candidate = String(trimmed[r])
        if !candidate.lowercased().hasPrefix("http") {
            candidate = "https://" + candidate
        }
        guard let url = URL(string: candidate), url.host != nil else { return nil }
        return normalize(url)
    }

    static func detectPlatform(fromText text: String) -> Platform? {
        guard let url = extractURL(from: text) else { return nil }
        let platform = detectPlatform(for: url)
        return platform == .unknown ? nil : platform
    }

    static func detectPlatform(for url: URL) -> Platform {
        guard let host = url.host?.lowercased() else { return .unknown }
        let base = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host

        if base == "instagram.com" || base.hasSuffix(".instagram.com") || base == "instagr.am" {
            return .instagram
        }
        if base == "tiktok.com" || base.hasSuffix(".tiktok.com") {
            return .tiktok
        }
        if base == "douyin.com" || base.hasSuffix(".douyin.com") || base == "iesdouyin.com" || base.hasSuffix(".iesdouyin.com") {
            return .douyin
        }
        if base == "x.com" || base.hasSuffix(".x.com") ||
           base == "twitter.com" || base.hasSuffix(".twitter.com") ||
           base == "t.co" {
            return .x
        }
        return .unknown
    }

    /// 需要先展开重定向的短链接。
    static func isShortLink(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        let short = ["t.co", "vm.tiktok.com", "vt.tiktok.com", "v.douyin.com"]
        if short.contains(host) { return true }
        // TikTok 的 https://www.tiktok.com/t/XXXX/ 形式短链
        if (host == "tiktok.com" || host.hasSuffix(".tiktok.com")), url.path.hasPrefix("/t/") {
            return true
        }
        // 抖音的 https://www.douyin.com/share/video/... 之外，v.douyin.com 已覆盖
        return false
    }

    /// 规范化：统一升级为 https、小写 scheme/host，去掉片段，保留必要查询参数。
    static func normalize(_ url: URL) -> URL {
        guard var comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        // 所有支持平台均使用 https；统一升级，避免无 scheme 链接被回退解析为 http。
        comps.scheme = "https"
        comps.host = comps.host?.lowercased()
        comps.fragment = nil
        return comps.url ?? url
    }
}
