import Foundation

/// 解析服务：短链接展开、平台分发、解析器选择。运行在 MainActor 上，读取设置后按值构造解析器。
@MainActor
final class ParserService {
    private let settings: SettingsStore

    init(settings: SettingsStore) {
        self.settings = settings
    }

    func parse(url: URL) async throws -> VideoInfo {
        let platform = LinkDetector.detectPlatform(for: url)
        guard platform != .unknown else { throw ParseError.unsupportedPlatform }

        let resolved = await RedirectResolver.resolveIfShort(url, platform: platform)
        let finalURL = LinkDetector.detectPlatform(for: resolved) == platform ? resolved : url

        let parser: any VideoParser
        switch platform {
        case .instagram:
            parser = InstagramParser(accessToken: settings.instagramAccessToken)
        case .tiktok:
            parser = TikTokParser()
        case .douyin:
            parser = DouyinParser()
        case .x:
            parser = XParser(bearerToken: settings.xBearerToken)
        case .unknown:
            throw ParseError.unsupportedPlatform
        }

        guard parser.canParse(finalURL) else {
            throw ParseError.invalidLink(platform: platform, reason: "链接格式无效，无法解析。")
        }
        return try await parser.parse(finalURL)
    }
}
