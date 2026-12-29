import Foundation

/// 轻量网络客户端：统一超时、错误映射与 JSON 解码。解析器共用。
struct NetworkClient: Sendable {
    let session: URLSession

    init(session: URLSession = NetworkClient.makeSession()) {
        self.session = session
    }

    static func makeSession() -> URLSession {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 60
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = [
            "Accept": "application/json",
            "User-Agent": "VideoSaver/1.0 (native SwiftUI)"
        ]
        return URLSession(configuration: config)
    }

    /// 只做传输层错误映射，HTTP 状态码交由调用方解释。
    func raw(_ request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: request)
        } catch let error as URLError {
            switch error.code {
            case .cancelled: throw ParseError.cancelled
            case .timedOut: throw ParseError.timeout
            default: throw ParseError.network(message: error.localizedDescription)
            }
        } catch {
            throw ParseError.network(message: error.localizedDescription)
        }
    }

    /// 获取并解码 JSON，同时把常见 HTTP 状态映射为面向用户的 ParseError。
    func fetchJSON<T: Decodable>(
        _ type: T.Type,
        request: URLRequest,
        platform: Platform,
        authHint: String
    ) async throws -> T {
        let (data, response) = try await raw(request)
        guard let http = response as? HTTPURLResponse else {
            throw ParseError.invalidResponse(message: "服务返回了无效的响应。")
        }
        guard (200..<300).contains(http.statusCode) else {
            switch http.statusCode {
            case 401, 403:
                throw ParseError.authorizationRequired(platform: platform, hint: authHint)
            case 429:
                throw ParseError.rateLimited(platform: platform)
            case 404:
                throw ParseError.unavailable(platform: platform, reason: "内容不存在、已删除或为私密内容。")
            case 400:
                throw ParseError.unavailable(platform: platform, reason: "链接无效或该内容无法通过授权接口访问。")
            default:
                throw ParseError.network(message: "平台服务暂时不可用（HTTP \(http.statusCode)）。")
            }
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw ParseError.invalidResponse(message: "服务返回了无法识别的数据。")
        }
    }
}
