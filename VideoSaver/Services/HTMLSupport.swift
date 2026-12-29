import Foundation

/// 抓取公开页面时使用的浏览器 User-Agent。
enum UserAgents {
    static let desktopChrome = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
    static let iPhoneSafari = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
}

/// 公开页面解析的通用工具：提取内嵌 JSON、反转义、递归查找字段。
enum HTMLSupport {

    /// 从 `start` 之后提取第一个完整的 JSON 对象（按花括号配对，忽略字符串内的括号）。
    static func jsonObject(in text: String, from start: String.Index) -> String? {
        guard let brace = text[start...].firstIndex(of: "{") else { return nil }
        var depth = 0
        var inString = false
        var escaped = false
        var index = brace
        while index < text.endIndex {
            let ch = text[index]
            if inString {
                if escaped {
                    escaped = false
                } else if ch == "\\" {
                    escaped = true
                } else if ch == "\"" {
                    inString = false
                }
            } else {
                if ch == "\"" {
                    inString = true
                } else if ch == "{" {
                    depth += 1
                } else if ch == "}" {
                    depth -= 1
                    if depth == 0 { return String(text[brace...index]) }
                }
            }
            index = text.index(after: index)
        }
        return nil
    }

    /// 抖音分享页：`window._ROUTER_DATA = {...}` 中的 JSON。
    static func routerDataJSON(from html: String) -> String? {
        guard let marker = html.range(of: "window._ROUTER_DATA") else { return nil }
        return jsonObject(in: html, from: marker.upperBound)
    }

    /// 提取指定 id 的 `<script>` 标签内的 JSON（如 TikTok 的 `__UNIVERSAL_DATA_FOR_REHYDRATION__`）。
    static func scriptJSON(in html: String, id: String) -> String? {
        guard let idRange = html.range(of: "id=\"\(id)\"") else { return nil }
        guard let gt = html[idRange.upperBound...].firstIndex(of: ">") else { return nil }
        let afterGT = html.index(after: gt)
        guard let end = html.range(of: "</script>", range: afterGT..<html.endIndex) else { return nil }
        let content = String(html[afterGT..<end.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        return content.isEmpty ? nil : content
    }

    /// 还原嵌在 JS 字符串里的 URL（`\/`、`\u0026` 等转义）。
    static func unescapeJS(_ raw: String) -> String {
        var result = raw.replacingOccurrences(of: "\\/", with: "/")
        if let regex = try? NSRegularExpression(pattern: #"\\u([0-9a-fA-F]{4})"#) {
            let ns = result as NSString
            let matches = regex.matches(in: result, options: [], range: NSRange(location: 0, length: ns.length))
            for match in matches.reversed() {
                let hex = ns.substring(with: match.range(at: 1))
                guard let code = UInt32(hex, radix: 16), let scalar = UnicodeScalar(code) else { continue }
                if let range = Range(match.range, in: result) {
                    result.replaceSubrange(range, with: String(Character(scalar)))
                }
            }
        }
        result = result.replacingOccurrences(of: "\\\"", with: "\"")
        result = result.replacingOccurrences(of: "\\n", with: "\n")
        result = result.replacingOccurrences(of: "\\t", with: " ")
        result = result.replacingOccurrences(of: "&amp;", with: "&")
        return result
    }

    static func upgradeHTTPS(_ url: URL) -> URL {
        guard var comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        if comps.scheme == "http" { comps.scheme = "https" }
        return comps.url ?? url
    }

    /// 从形如 `{ "url_list": ["https://..."] }` 的字典里取第一个 http(s) 地址。
    static func firstURL(in dict: [String: Any]) -> URL? {
        guard let list = dict["url_list"] as? [String] else { return nil }
        for raw in list {
            if let url = URL(string: raw), let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                return upgradeHTTPS(url)
            }
        }
        return nil
    }

    /// 递归查找包含视频的 item（抖音 `item_list` / `aweme_detail`）。
    static func findVideoItem(in object: Any) -> [String: Any]? {
        if let dict = object as? [String: Any] {
            if let list = dict["item_list"] as? [[String: Any]], let first = list.first, first["video"] != nil {
                return first
            }
            if let detail = dict["aweme_detail"] as? [String: Any], detail["video"] != nil {
                return detail
            }
            for (_, value) in dict {
                if let found = findVideoItem(in: value) { return found }
            }
        } else if let array = object as? [Any] {
            for value in array {
                if let found = findVideoItem(in: value) { return found }
            }
        }
        return nil
    }

    /// 递归查找指定 key 对应的字典（如 TikTok 的 `itemStruct`）。
    static func findDictionary(in object: Any, key: String) -> [String: Any]? {
        if let dict = object as? [String: Any] {
            if let value = dict[key] as? [String: Any] { return value }
            for (_, value) in dict {
                if let found = findDictionary(in: value, key: key) { return found }
            }
        } else if let array = object as? [Any] {
            for value in array {
                if let found = findDictionary(in: value, key: key) { return found }
            }
        }
        return nil
    }

    /// 从清晰度名称里推断高度（如 `normal_540_0`、`bytevc1_1080p_1`）。
    static func heightFromGear(_ gear: String) -> Int? {
        let known: Set<Int> = [240, 360, 480, 540, 576, 720, 1080, 1440, 2160]
        guard let regex = try? NSRegularExpression(pattern: #"(\d{3,4})"#) else { return nil }
        let ns = gear as NSString
        let matches = regex.matches(in: gear, options: [], range: NSRange(location: 0, length: ns.length))
        var candidates: [Int] = []
        for match in matches {
            if let value = Int(ns.substring(with: match.range(at: 1))), value >= 240, value <= 4320 {
                candidates.append(value)
            }
        }
        if let exact = candidates.first(where: { known.contains($0) }) { return exact }
        return candidates.max()
    }

    static func resolutionLabel(height: Int?) -> String? {
        guard let height, height >= 240 else { return nil }
        return height >= 2160 ? "4K" : "\(height)p"
    }

    /// 从播放地址里推断清晰度，例如 `...?ratio=720p&...` 或 `.../1080x1920/...`。
    static func heightFromPlayURL(_ url: URL) -> Int? {
        let text = url.absoluteString
        let ns = text as NSString
        if let regex = try? NSRegularExpression(pattern: #"ratio=(\d{3,4})p"#),
           let match = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)) {
            return Int(ns.substring(with: match.range(at: 1)))
        }
        if let regex = try? NSRegularExpression(pattern: #"/(\d{3,4})x(\d{3,4})/"#),
           let match = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)),
           let w = Int(ns.substring(with: match.range(at: 1))),
           let h = Int(ns.substring(with: match.range(at: 2))) {
            return min(w, h)
        }
        return nil
    }
}
