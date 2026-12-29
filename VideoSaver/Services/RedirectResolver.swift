import Foundation

/// 只跟随一次重定向并记录目标地址；不下载目标页面正文。
final class RedirectProbe: NSObject, URLSessionTaskDelegate {
    private let lock = NSLock()
    private var redirectTarget: URL?
    private let fallback: URL

    init(fallback: URL) {
        self.fallback = fallback
    }

    var resolved: URL {
        lock.lock()
        defer { lock.unlock() }
        return redirectTarget ?? fallback
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        lock.lock()
        if redirectTarget == nil { redirectTarget = request.url }
        lock.unlock()
        completionHandler(nil)
    }
}

/// 展开短链接（t.co / vm.tiktok.com / v.douyin.com / tiktok.com/t/ 等）到最终地址。
enum RedirectResolver {

    static func resolveIfShort(_ url: URL, platform: Platform, depth: Int = 0) async -> URL {
        guard LinkDetector.isShortLink(url), depth < 3 else { return url }

        let probe = RedirectProbe(fallback: url)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 20
        config.httpShouldSetCookies = false
        let session = URLSession(configuration: config, delegate: probe, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.httpMethod = "GET"
        request.setValue(UserAgents.iPhoneSafari, forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        _ = try? await session.data(for: request)

        let resolved = probe.resolved
        if resolved != url {
            if LinkDetector.detectPlatform(for: resolved) == platform {
                if LinkDetector.isShortLink(resolved) {
                    return await resolveIfShort(resolved, platform: platform, depth: depth + 1)
                }
                return resolved
            }
            return await resolveIfShort(resolved, platform: platform, depth: depth + 1)
        }
        return url
    }
}
