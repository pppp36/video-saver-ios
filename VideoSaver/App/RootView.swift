import SwiftUI

struct RootView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var env = environment
        TabView(selection: $env.selectedTab) {
            Tab("首页", systemImage: "house.fill", value: AppTab.home) {
                HomeView()
            }
            Tab("下载", systemImage: "arrow.down.circle.fill", value: AppTab.downloads) {
                DownloadsView()
            }
            Tab("历史", systemImage: "clock.fill", value: AppTab.history) {
                HistoryView()
            }
            Tab("设置", systemImage: "gearshape.fill", value: AppTab.settings) {
                SettingsView()
            }
        }
        .tint(AppTheme.accent)
    }
}
