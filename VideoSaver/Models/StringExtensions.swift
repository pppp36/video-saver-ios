import Foundation

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 去除空白后的非空字符串，否则返回 nil。
    var nonEmpty: String? {
        let value = trimmed
        return value.isEmpty ? nil : value
    }
}
