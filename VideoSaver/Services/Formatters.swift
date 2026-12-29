import Foundation

/// 展示用的格式化工具。
enum Formatters {
    private static let byteCount = ByteCountFormatter()

    static func fileSize(_ bytes: Int64) -> String {
        guard bytes >= 0 else { return "—" }
        if bytes == 0 { return "0 KB" }
        byteCount.countStyle = .file
        byteCount.allowedUnits = [.useKB, .useMB, .useGB]
        byteCount.includesUnit = true
        byteCount.isAdaptive = true
        return byteCount.string(fromByteCount: bytes)
    }

    static func speed(_ bytesPerSecond: Double) -> String {
        guard bytesPerSecond > 0 else { return "0 KB/s" }
        return fileSize(Int64(bytesPerSecond)) + "/s"
    }

    static func duration(_ seconds: Double?) -> String? {
        guard let seconds, seconds > 0 else { return nil }
        let total = Int(seconds.rounded())
        let minutes = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", minutes, secs)
    }
}
