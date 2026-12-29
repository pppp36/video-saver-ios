import SwiftUI

/// 底部导航栏的四页。
enum AppTab: String, CaseIterable, Identifiable {
    case home
    case downloads
    case history
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "首页"
        case .downloads: return "下载"
        case .history: return "历史"
        case .settings: return "设置"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .downloads: return "arrow.down.circle.fill"
        case .history: return "clock.fill"
        case .settings: return "gearshape.fill"
        }
    }
}
