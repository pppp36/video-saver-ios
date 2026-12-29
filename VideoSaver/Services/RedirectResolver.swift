import Foundation

/// 展开短链接（t.co / vm.tiktok.com / v.douyin.com 等）到最终地址，便于提取帖子 ID。
enum RedirectResolver {

    static func resolveIfShort(_ url: URL, platform: Platform) async -> URL {
        guard LinkDetector.isShortLink(url) else { return url }

        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalCacheData

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let final = response.url {
                // 只信任仍属于同一平台的最终地址，避免被重定向到无关页面。
                return LinkDetector.detectPlatform(for: final) == platform ? final : url
            }
        } catch {
            // 展开失败则回退原始链接，交给解析器处理并给出明确错误。
        }
        return url
    }
}
