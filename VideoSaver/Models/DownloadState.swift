import Foundation

/// 单个下载任务的生命周期状态。
enum DownloadState: Equatable {
    case queued
    case downloading
    case completed
    case failed(String)
    case cancelled

    var isFinished: Bool {
        switch self {
        case .completed, .cancelled: return true
        case .queued, .downloading, .failed: return false
        }
    }

    var isActive: Bool {
        switch self {
        case .queued, .downloading: return true
        case .completed, .failed, .cancelled: return false
        }
    }

    var isFailed: Bool {
        if case .failed = self { return true }
        return false
    }

    var title: String {
        switch self {
        case .queued: return "等待中"
        case .downloading: return "下载中"
        case .completed: return "已完成"
        case .failed: return "失败"
        case .cancelled: return "已取消"
        }
    }
}
