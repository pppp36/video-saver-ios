import Foundation

/// 解析过程中的统一错误模型，直接映射为面向用户的提示。
enum ParseError: LocalizedError, Equatable {
    case emptyInput
    case noLinkFound
    case unsupportedPlatform
    case invalidLink(platform: Platform, reason: String)
    case authorizationRequired(platform: Platform, hint: String)
    case unavailable(platform: Platform, reason: String)
    case rateLimited(platform: Platform)
    case network(message: String)
    case timeout
    case invalidResponse(message: String)
    case cancelled

    var title: String {
        switch self {
        case .emptyInput: return "还没有链接"
        case .noLinkFound: return "未找到链接"
        case .unsupportedPlatform: return "暂不支持该平台"
        case .invalidLink: return "链接无效"
        case .authorizationRequired: return "需要授权配置"
        case .unavailable: return "暂时无法解析"
        case .rateLimited: return "请求过于频繁"
        case .network: return "网络连接失败"
        case .timeout: return "请求超时"
        case .invalidResponse: return "解析失败"
        case .cancelled: return "已取消"
        }
    }

    var message: String {
        switch self {
        case .emptyInput:
            return "请先粘贴或输入一个视频链接。"
        case .noLinkFound:
            return "在输入内容中没有识别到有效的网址。"
        case .unsupportedPlatform:
            return "当前版本支持 Instagram、TikTok、抖音和 X。"
        case .invalidLink(_, let reason):
            return reason
        case .authorizationRequired(_, let hint):
            return hint
        case .unavailable(_, let reason):
            return reason
        case .rateLimited(let platform):
            return "\(platform.displayName) 暂时限制了请求频率，请稍后再试。"
        case .network(let message):
            return message
        case .timeout:
            return "连接平台超时，请检查网络后重试。"
        case .invalidResponse(let message):
            return message
        case .cancelled:
            return "本次解析已取消。"
        }
    }

    var suggestion: String {
        switch self {
        case .authorizationRequired:
            return "前往「设置 → 解析授权」完成配置后再试。"
        case .network, .timeout:
            return "请检查网络连接，或稍后重试。"
        case .rateLimited:
            return "请等待片刻后再试。"
        case .unavailable:
            return "本应用不会绕过登录、DRM 或访问控制，也不会伪造解析结果。"
        default:
            return "请检查链接是否完整、是否可公开访问。"
        }
    }

    var symbolName: String {
        switch self {
        case .authorizationRequired: return "lock.shield"
        case .network, .timeout: return "wifi.exclamationmark"
        case .rateLimited: return "hourglass"
        case .unavailable: return "eye.slash"
        case .unsupportedPlatform: return "questionmark.circle"
        case .emptyInput, .noLinkFound, .invalidLink: return "link.badge.plus"
        default: return "exclamationmark.triangle"
        }
    }

    var errorDescription: String? { "\(title)：\(message)" }
}
