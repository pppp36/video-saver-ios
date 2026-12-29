import Foundation

/// 抖音解析器：抖音开放平台暂未提供面向任意公开分享链接的授权解析接口。
/// 为遵守平台授权与访问限制，本应用如实返回“暂不可用”，不抓取网页、不伪造结果。
struct DouyinParser: VideoParser {
    let platform: Platform = .douyin

    func canParse(_ url: URL) -> Bool {
        LinkDetector.detectPlatform(for: url) == .douyin
    }

    func parse(_ url: URL) async throws -> VideoInfo {
        throw ParseError.unavailable(
            platform: .douyin,
            reason: "抖音开放平台暂未提供面向任意公开分享链接的授权解析接口。为遵守平台授权与访问限制，本应用不会抓取网页、不会伪造解析，也不会绕过登录或签名校验。"
        )
    }
}
