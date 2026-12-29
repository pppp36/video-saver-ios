import Foundation

/// 平台解析器协议：所有解析模块统一返回 VideoInfo。
protocol VideoParser: Sendable {
    var platform: Platform { get }
    func canParse(_ url: URL) -> Bool
    func parse(_ url: URL) async throws -> VideoInfo
}
