import Foundation
import SwiftData
import Observation

/// 下载历史的读写封装，统一走 MVVM 的数据层。
@MainActor
@Observable
final class HistoryStore {
    private(set) var records: [DownloadRecord] = []
    private let context: ModelContext

    init(context: ModelContext) {
        self.context = context
        reload()
    }

    func reload() {
        let descriptor = FetchDescriptor<DownloadRecord>(
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
        )
        records = (try? context.fetch(descriptor)) ?? []
    }

    func add(_ record: DownloadRecord) {
        context.insert(record)
        save()
        reload()
    }

    func delete(_ record: DownloadRecord) {
        context.delete(record)
        save()
        reload()
    }

    func deleteAll() {
        for record in records {
            context.delete(record)
        }
        save()
        reload()
    }

    private func save() {
        try? context.save()
    }
}
