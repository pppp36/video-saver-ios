import SwiftUI

struct HomeView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var inputFocused: Bool

    var body: some View {
        @Bindable var env = environment
        @Bindable var vm = env.home

        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    header

                    inputCard(vm)

                    if vm.clipboardAvailable && vm.inputText.isEmpty {
                        clipboardHint(vm)
                    }

                    PrimaryButton(
                        title: vm.isLoading ? "正在解析…" : "开始解析",
                        systemImage: vm.isLoading ? nil : "magnifyingglass",
                        disabled: vm.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        loading: vm.isLoading
                    ) {
                        inputFocused = false
                        vm.startParse()
                    }

                    supportedPlatforms

                    switch vm.phase {
                    case .idle:
                        EmptyView()
                    case .loading:
                        loadingCard
                    case .loaded(let info):
                        ParseResultCard(
                            info: info,
                            selectedAssetID: $vm.selectedAssetID,
                            onSave: { asset in env.startDownload(info: info, asset: asset) }
                        )
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.96)),
                            removal: .opacity
                        ))
                    case .failed(let error):
                        errorCard(error)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
            }
            .background { LiquidBackground() }
            .scrollDismissesKeyboard(.interactively)
            .toolbar(.hidden, for: .navigationBar)
            .task { await vm.refreshClipboardAvailability() }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    Task { await vm.refreshClipboardAvailability() }
                }
            }
            .animation(.spring(response: 0.45, dampingFraction: 0.86), value: vm.phase)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            AppLogo()
            VStack(alignment: .leading, spacing: 2) {
                Text("Video Saver")
                    .font(.title2.bold())
                Text("保存公开授权的视频")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.top, 8)
    }

    private func inputCard(_ viewModel: HomeViewModel) -> some View {
        @Bindable var vm = viewModel
        return GlassCard(interactive: true) {
            VStack(alignment: .leading, spacing: 12) {
                TextField("粘贴视频链接…", text: $vm.inputText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.body)
                    .focused($inputFocused)
                    .onChange(of: vm.inputText) { _, _ in vm.onInputChanged() }

                HStack(spacing: 10) {
                    if let platform = vm.detectedPlatform {
                        HStack(spacing: 6) {
                            PlatformGlyph(platform: platform, size: 22)
                            Text(platform.displayName)
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .glassEffect(.regular, in: .capsule)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    } else {
                        Text("支持 Instagram · TikTok · 抖音 · X")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        vm.pasteFromClipboard()
                    } label: {
                        Label("粘贴", systemImage: "doc.on.clipboard")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.glass)
                    .tint(AppTheme.accent)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: vm.detectedPlatform)
    }

    private func clipboardHint(_ vm: HomeViewModel) -> some View {
        Button {
            vm.pasteFromClipboard()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "doc.on.clipboard")
                Text("检测到剪贴板中有链接，点按粘贴")
                    .font(.subheadline)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .controlSize(.regular)
        .tint(.primary)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private var supportedPlatforms: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("支持平台")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 0) {
                ForEach(Platform.supported) { platform in
                    VStack(spacing: 8) {
                        PlatformGlyph(platform: platform, size: 48)
                        Text(platform.displayName)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var loadingCard: some View {
        GlassCard {
            HStack(spacing: 14) {
                ProgressView().tint(AppTheme.accent)
                Text("正在通过授权接口解析…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func errorCard(_ error: ParseError) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: error.symbolName)
                        .font(.title3)
                        .foregroundStyle(AppTheme.pink)
                    Text(error.title)
                        .font(.headline)
                }
                Text(error.message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if !error.suggestion.isEmpty {
                    Text(error.suggestion)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }
}
