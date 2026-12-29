import Foundation
import SwiftData
import Observation

/// 应用级环境：持有各服务与视图模型，通过 SwiftUI 环境注入。
@MainActor
@Observable
final class AppEnvironment {
    var selectedTab: AppTab = .home

    let settings: SettingsStore
    let history: HistoryStore
    let downloads: DownloadManager
    let parserService: ParserService
    let home: HomeViewModel
    let modelContainer: ModelContainer

    init() {
        let container: ModelContainer
        do {
            container = try ModelContainer(for: DownloadRecord.self)
        } catch {
            container = try! ModelContainer(
                for: DownloadRecord.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
        }
        modelContainer = container

        let context = ModelContext(container)
        context.autosaveEnabled = true

        let settings = SettingsStore()
        let history = HistoryStore(context: context)
        let downloads = DownloadManager(history: history, settings: settings)
        let parserService = ParserService(settings: settings)

        self.settings = settings
        self.history = history
        self.downloads = downloads
        self.parserService = parserService
        self.home = HomeViewModel(parserService: parserService)
    }

    func startDownload(info: VideoInfo, asset: VideoAsset) {
        downloads.enqueue(info: info, asset: asset)
        selectedTab = .downloads
    }
}
