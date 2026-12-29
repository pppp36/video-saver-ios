import SwiftUI

/// 支持的视频平台，也是链接识别的结果。
enum Platform: String, Codable, CaseIterable, Identifiable, Sendable {
    case instagram
    case tiktok
    case douyin
    case x
    case unknown

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .instagram: return "Instagram"
        case .tiktok: return "TikTok"
        case .douyin: return "抖音"
        case .x: return "X"
        case .unknown: return "未知平台"
        }
    }

    var symbolName: String {
        switch self {
        case .instagram: return "camera.aperture"
        case .tiktok: return "music.note"
        case .douyin: return "play.rectangle.fill"
        case .x: return "xmark"
        case .unknown: return "link"
        }
    }

    /// 品牌徽标使用的渐变色。
    var gradientColors: [Color] {
        switch self {
        case .instagram:
            return [Color(hex: 0xFEDA75), Color(hex: 0xFA7E1E), Color(hex: 0xD62976), Color(hex: 0x962FBF)]
        case .tiktok:
            return [Color(hex: 0x22F2F2), Color(hex: 0x14B8C7), Color(hex: 0xFE2C55)]
        case .douyin:
            return [Color(hex: 0x161823), Color(hex: 0x0E7490), Color(hex: 0x25D3C0)]
        case .x:
            return [Color(hex: 0x0E0F13), Color(hex: 0x3A3D46)]
        case .unknown:
            return [Color(hex: 0x8E8E93), Color(hex: 0x636366)]
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 徽标在浅色背景下的辉光颜色。
    var glowColor: Color {
        switch self {
        case .instagram: return Color(hex: 0xE1306C)
        case .tiktok: return Color(hex: 0x14B8C7)
        case .douyin: return Color(hex: 0x0E7490)
        case .x: return Color(hex: 0x3A3D46)
        case .unknown: return Color(hex: 0x8E8E93)
        }
    }

    static var supported: [Platform] {
        [.instagram, .tiktok, .douyin, .x]
    }
}
