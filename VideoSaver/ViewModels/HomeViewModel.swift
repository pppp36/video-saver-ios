import Foundation
import Observation

/// 首页视图模型：链接输入、平台识别、剪贴板检测、解析流程。
@MainActor
@Observable
final class HomeViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded(VideoInfo)
        case failed(ParseError)
    }

    var inputText: String = ""
    var detectedPlatform: Platform?
    var clipboardAvailable: Bool = false
    var selectedAssetID: String?
    private(set) var phase: Phase = .idle

    private let parserService: ParserService
    private var currentTask: Task<Void, Never>?

    init(parserService: ParserService) {
        self.parserService = parserService
    }

    var isLoading: Bool {
        if case .loading = phase { return true }
        return false
    }

    func onInputChanged() {
        detectedPlatform = LinkDetector.detectPlatform(fromText: inputText)
        if inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            phase = .idle
        }
    }

    func pasteFromClipboard() {
        if let string = ClipboardService.readString() {
            inputText = string
            onInputChanged()
        }
    }

    func refreshClipboardAvailability() async {
        clipboardAvailable = await ClipboardService.hasProbableWebURL()
    }

    func clear() {
        currentTask?.cancel()
        inputText = ""
        detectedPlatform = nil
        selectedAssetID = nil
        phase = .idle
    }

    func startParse() {
        guard let url = LinkDetector.extractURL(from: inputText) else {
            phase = .failed(.noLinkFound)
            return
        }
        currentTask?.cancel()
        phase = .loading

        currentTask = Task { [weak self] in
            guard let self else { return }
            do {
                let info = try await self.parserService.parse(url: url)
                guard !Task.isCancelled else { return }
                self.selectedAssetID = info.downloadableAssets.first?.id
                self.phase = .loaded(info)
            } catch let error as ParseError {
                guard !Task.isCancelled else { return }
                self.phase = .failed(error)
            } catch {
                guard !Task.isCancelled else { return }
                self.phase = .failed(.network(message: error.localizedDescription))
            }
        }
    }

    func selectAsset(_ id: String) {
        selectedAssetID = id
    }
}
