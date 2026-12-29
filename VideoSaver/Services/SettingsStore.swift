import Foundation
import Observation

/// 应用设置。普通偏好存 UserDefaults，令牌存 Keychain。
@MainActor
@Observable
final class SettingsStore {
    private enum DefaultsKey: String {
        case autoDetectClipboard = "autoDetectClipboard"
        case autoSaveToPhotos = "autoSaveToPhotos"
    }

    private let defaults: UserDefaults

    /// 进入前台时静默检测剪贴板中是否含有链接（只读元数据，不读取内容）。
    var autoDetectClipboard: Bool {
        didSet { defaults.set(autoDetectClipboard, forKey: DefaultsKey.autoDetectClipboard.rawValue) }
    }

    /// 下载完成后自动保存到相册。
    var autoSaveToPhotos: Bool {
        didSet { defaults.set(autoSaveToPhotos, forKey: DefaultsKey.autoSaveToPhotos.rawValue) }
    }

    /// X 官方 API v2 Bearer Token。
    var xBearerToken: String {
        didSet { KeychainStore.shared.set(xBearerToken, for: .xBearerToken) }
    }

    /// Instagram（Meta）oEmbed 访问令牌。
    var instagramAccessToken: String {
        didSet { KeychainStore.shared.set(instagramAccessToken, for: .instagramAccessToken) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.autoDetectClipboard = defaults.object(forKey: DefaultsKey.autoDetectClipboard.rawValue) as? Bool ?? true
        self.autoSaveToPhotos = defaults.object(forKey: DefaultsKey.autoSaveToPhotos.rawValue) as? Bool ?? true
        self.xBearerToken = KeychainStore.shared.string(for: .xBearerToken) ?? ""
        self.instagramAccessToken = KeychainStore.shared.string(for: .instagramAccessToken) ?? ""
    }

    func clearAuthorization() {
        xBearerToken = ""
        instagramAccessToken = ""
        KeychainStore.shared.delete(.xBearerToken)
        KeychainStore.shared.delete(.instagramAccessToken)
    }
}
