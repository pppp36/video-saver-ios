# Video Saver

原生 iOS 视频保存应用（Swift + SwiftUI · iOS 26 · Liquid Glass）。

## 功能

- 识别 Instagram / TikTok / 抖音 / X 的视频链接，自动识别平台
- 隐私友好的剪贴板检测（仅静默检测是否含链接，不读取内容、不弹授权提示）
- 手动粘贴 + 一键粘贴
- 显示封面、标题、作者、时长（有合法可用的数据时）
- 视频预览（AVKit）
- 合法授权的视频下载（URLSession + 进度 + 速度 + 重试）
- 保存到相册（仅申请“添加”权限）
- 下载历史（SwiftData）、删除历史

## 解析架构（统一返回 VideoInfo）

`VideoParser` 协议 + 四个实现：

| 平台 | 解析器 | 解析方式 | 结果 |
| --- | --- | --- | --- |
| Instagram | `InstagramParser` | 公开嵌入页面（`/embed/captioned/`），失败可回退官方 oEmbed 元数据 | 可下载 MP4 |
| TikTok | `TikTokParser` | 公开视频页 `__UNIVERSAL_DATA_FOR_REHYDRATION__`，失败回退 oEmbed | 可下载 MP4（无水印优先） |
| 抖音 | `DouyinParser` | 公开分享页 `window._ROUTER_DATA` → 多码率 `play_addr`（playwm→play 去水印） | 可下载 MP4 |
| X | `XParser` | 官方 API v2（需 Bearer Token） | 可下载 MP4 |

解析仅针对公开可访问的内容，不绕过登录验证、访问控制或 DRM；若平台要求登录/验证则如实提示失败。

## 技术栈

AVKit · URLSession · Photos · SwiftData · UIPasteboard · Swift Concurrency · MVVM · Liquid Glass（`glassEffect` / `GlassEffectContainer` / `.buttonStyle(.glassProminent)`）

## 目录结构

```
VideoSaver/
  App/            # 入口、环境、根视图
  Models/         # Platform、VideoInfo、DownloadRecord 等
  Services/       # 网络、解析、下载、相册、历史、设置、剪贴板
  Parsers/        # VideoParser 协议 + 四平台实现
  ViewModels/     # HomeViewModel
  Views/          # 四页 + 组件
  Resources/      # Info.plist、Assets.xcassets
VideoSaverTests/  # 链接识别、解析器、格式化单元测试
```

## 本地构建（macOS + Xcode 26）

```bash
brew install xcodegen
xcodegen generate
open VideoSaver.xcodeproj
```

## 无 Mac 构建 / 获取 IPA

本仓库的 GitHub Actions（`.github/workflows/build-ipa.yml`）在 `macos-26-intel` 上自动生成 `.xcodeproj`、跑单元测试、归档并打包 **未签名 IPA**。

> 未签名 IPA 不能直接安装到普通 iPhone。需要在 Windows 上用 Sideloadly / AltStore / Feather 等工具，用你自己的 Apple ID（或个人证书）签名后侧载，或用企业证书分发。App 需要 iOS 26。
