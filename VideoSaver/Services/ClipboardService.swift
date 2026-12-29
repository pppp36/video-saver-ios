import Foundation
import UIKit

/// 剪贴板服务：尊重隐私。检测只读元数据、不弹系统提示；读取仅在用户主动点击时发生。
enum ClipboardService {

    /// 静默检测剪贴板中是否存在“可能是网址”的内容。不读取实际内容，不会触发系统粘贴授权弹窗。
    static func hasProbableWebURL() async -> Bool {
        await withCheckedContinuation { continuation in
            UIPasteboard.general.detectPatterns(for: [.probableWebURL]) { result in
                if case .success(let detected) = result {
                    continuation.resume(returning: detected.contains(.probableWebURL))
                } else {
                    continuation.resume(returning: false)
                }
            }
        }
    }

    /// 读取剪贴板文本（仅在用户点击“粘贴”时调用，属用户主动操作）。
    static func readString() -> String? {
        if let url = UIPasteboard.general.url {
            return url.absoluteString
        }
        return UIPasteboard.general.string
    }
}
