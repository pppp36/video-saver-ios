import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var env = environment
        @Bindable var settings = env.settings

        NavigationStack {
            Form {
                generalSection(settings)
                authorizationSection(settings)
                storageSection(env)
                aboutSection
            }
            .navigationTitle("设置")
            .scrollContentBackground(.hidden)
            .background { LiquidBackground() }
        }
    }

    private func generalSection(_ settings: SettingsStore) -> some View {
        @Bindable var settings = settings
        return Section {
            Toggle(isOn: $settings.autoDetectClipboard) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("自动检测剪贴板")
                        Text("仅静默检测是否含链接，不读取内容、不弹授权提示。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "doc.on.clipboard")
                }
            }
            Toggle(isOn: $settings.autoSaveToPhotos) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("下载后自动保存到相册")
                        Text("关闭后，下载完成后可手动保存。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "photo.on.rectangle.angled")
                }
            }
        } header: {
            Text("通用")
        }
    }

    private func authorizationSection(_ settings: SettingsStore) -> some View {
        @Bindable var settings = settings
        return Section {
            SecureField("X API Bearer Token", text: $settings.xBearerToken)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .overlay(alignment: .trailing) {
                    if !settings.xBearerToken.isEmpty {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                }

            SecureField("Instagram 访问令牌", text: $settings.instagramAccessToken)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .overlay(alignment: .trailing) {
                    if !settings.instagramAccessToken.isEmpty {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                }

            Button("清除授权令牌", role: .destructive) {
                settings.clearAuthorization()
            }
        } header: {
            Text("解析授权")
        } footer: {
            Text("本应用仅调用各平台官方接口：X 使用官方 API v2，Instagram 使用 Meta oEmbed。TikTok 仅使用公开 oEmbed 元数据，抖音暂无面向任意公开链接的授权解析接口（会显示「暂不可用」而非伪造结果）。本应用不抓取网页、不绕过登录验证、访问控制或 DRM。令牌仅保存在本机钥匙串中。")
        }
    }

    private func storageSection(_ env: AppEnvironment) -> some View {
        Section {
            Button("清除下载缓存") {
                if let dir = try? DownloadManager.downloadDirectory() {
                    try? FileManager.default.removeItem(at: dir)
                }
            }
            Button("清空历史记录", role: .destructive) {
                env.history.deleteAll()
            }
        } header: {
            Text("存储")
        }
    }

    private var aboutSection: some View {
        Section {
            LabeledContent("版本", value: "1.0.0")
            LabeledContent("最低系统", value: "iOS 26")
            LabeledContent("架构", value: "SwiftUI · MVVM")
        } header: {
            Text("关于")
        } footer: {
            Text("Video Saver 仅用于保存你拥有或已获授权的内容。请遵守各平台的条款与创作者版权。")
        }
    }
}
