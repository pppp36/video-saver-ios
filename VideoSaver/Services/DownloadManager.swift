import Foundation
import Observation

enum DownloadError: LocalizedError {
    case http(Int)
    case noData
    case photoAuthorization

    var errorDescription: String? {
        switch self {
        case .http(let code): return "服务器返回错误（HTTP \(code)）。"
        case .noData: return "未收到有效数据。"
        case .photoAuthorization: return "没有相册写入权限。"
        }
    }
}

/// 负责下载任务的调度、进度、速度、重试，以及完成后的相册保存与历史记录。
@MainActor
@Observable
final class DownloadManager {
    private(set) var tasks: [DownloadTask] = []
    private var jobs: [UUID: Task<Void, Never>] = [:]

    private let history: HistoryStore
    private let settings: SettingsStore
    private let photoService: PhotoLibraryService

    init(history: HistoryStore, settings: SettingsStore, photoService: PhotoLibraryService = PhotoLibraryService()) {
        self.history = history
        self.settings = settings
        self.photoService = photoService
    }

    var activeCount: Int {
        tasks.filter(\.state.isActive).count
    }

    static func downloadDirectory() throws -> URL {
        let caches = try FileManager.default.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let dir = caches.appendingPathComponent("Downloads", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func enqueue(info: VideoInfo, asset: VideoAsset) {
        // 同一资源已在排队/下载/完成时，不重复创建任务。
        if let existing = tasks.first(where: { $0.remoteURL == asset.url && ($0.state.isActive || $0.state == .completed) }) {
            return
        }
        let task = DownloadTask(
            videoID: info.id,
            title: info.title,
            authorName: info.authorName,
            platform: info.platform,
            qualityLabel: asset.label,
            thumbnailURL: info.thumbnailURL,
            sourceURL: info.sourceURL,
            remoteURL: asset.url,
            fileExtension: asset.fileExtension,
            headers: asset.headers,
            durationSeconds: info.durationSeconds
        )
        tasks.insert(task, at: 0)
        run(task)
    }

    func retry(_ task: DownloadTask) {
        // 已下载成功但未保存到相册：只重试保存，避免重复下载。
        if task.state == .completed, task.localFileURL != nil, !task.savedToPhotos {
            saveToPhotos(task)
            return
        }
        guard task.state.isFailed || task.state == .cancelled else { return }
        reset(task)
        run(task)
    }

    func cancel(_ task: DownloadTask) {
        jobs[task.id]?.cancel()
    }

    func saveToPhotos(_ task: DownloadTask) {
        guard task.state == .completed, let url = task.localFileURL else { return }
        let job = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.photoService.saveVideo(at: url)
                task.savedToPhotos = true
                task.errorMessage = nil
            } catch {
                task.errorMessage = "保存到相册失败：\(error.localizedDescription)"
            }
        }
        jobs[task.id] = job
    }

    func clearFinished() {
        for task in tasks where task.state.isFinished {
            if task.state == .cancelled, let url = task.localFileURL {
                try? FileManager.default.removeItem(at: url)
            }
        }
        tasks.removeAll { $0.state.isFinished }
    }

    // MARK: - Internal

    private func reset(_ task: DownloadTask) {
        task.state = .queued
        task.progress = 0
        task.receivedBytes = 0
        task.totalBytes = 0
        task.speedBytesPerSecond = 0
        task.errorMessage = nil
    }

    private func run(_ task: DownloadTask) {
        let job = Task { [weak self] in
            guard let self else { return }
            await self.perform(task)
        }
        jobs[task.id] = job
    }

    private func perform(_ task: DownloadTask) async {
        do {
            try await download(task)
        } catch is CancellationError {
            finishCancelled(task)
        } catch let error as URLError where error.code == .cancelled {
            finishCancelled(task)
        } catch let error as DownloadError {
            task.state = .failed(error.errorDescription ?? "下载失败。")
        } catch {
            task.state = .failed(error.localizedDescription)
        }
        jobs[task.id] = nil
    }

    private func finishCancelled(_ task: DownloadTask) {
        task.state = .cancelled
        if let url = task.localFileURL {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func download(_ task: DownloadTask) async throws {
        var request = URLRequest(url: task.remoteURL)
        request.timeoutInterval = 60
        for (key, value) in task.headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse else { throw DownloadError.noData }
        guard (200..<300).contains(http.statusCode) else { throw DownloadError.http(http.statusCode) }

        let total = http.expectedContentLength
        task.totalBytes = max(0, total)

        let directory = try Self.downloadDirectory()
        let ext = task.fileExtension.isEmpty ? "mp4" : task.fileExtension
        let fileURL = directory.appendingPathComponent("\(task.id.uuidString).\(ext)")
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try FileManager.default.removeItem(at: fileURL)
        }
        FileManager.default.createFile(atPath: fileURL.path, contents: nil)
        let handle = try FileHandle(forWritingTo: fileURL)
        task.localFileURL = fileURL
        task.state = .downloading

        var received: Int64 = 0
        var buffer = Data(capacity: 256 * 1024)
        var lastTick = Date()
        var lastBytes: Int64 = 0
        var emaSpeed = 0.0

        do {
            for try await byte in bytes {
                try Task.checkCancellation()
                buffer.append(byte)
                if buffer.count >= 256 * 1024 {
                    try handle.write(contentsOf: buffer)
                    received += Int64(buffer.count)
                    buffer.removeAll(keepingCapacity: true)
                    tick(task, received: received, total: total, lastTick: &lastTick, lastBytes: &lastBytes, ema: &emaSpeed)
                }
            }
            if !buffer.isEmpty {
                try handle.write(contentsOf: buffer)
                received += Int64(buffer.count)
            }
        } catch {
            try? handle.close()
            throw error
        }
        try handle.close()

        task.receivedBytes = received
        task.progress = 1.0
        task.speedBytesPerSecond = 0
        task.completedAt = Date()

        var saved = false
        if settings.autoSaveToPhotos {
            do {
                try await photoService.saveVideo(at: fileURL)
                saved = true
            } catch {
                saved = false
                task.errorMessage = "视频已下载，但保存到相册失败：\(error.localizedDescription)"
            }
        }
        task.savedToPhotos = saved
        task.state = .completed

        history.add(DownloadRecord(
            title: task.title,
            authorName: task.authorName,
            platform: task.platform,
            qualityLabel: task.qualityLabel,
            sourceURL: task.sourceURL,
            thumbnailURL: task.thumbnailURL,
            fileSizeBytes: task.receivedBytes,
            durationSeconds: task.durationSeconds,
            savedToPhotos: saved
        ))
    }

    private func tick(
        _ task: DownloadTask,
        received: Int64,
        total: Int64,
        lastTick: inout Date,
        lastBytes: inout Int64,
        ema: inout Double
    ) {
        let now = Date()
        let dt = now.timeIntervalSince(lastTick)
        guard dt >= 0.2 else { return }
        let db = received - lastBytes
        let instant = Double(db) / max(dt, 0.001)
        ema = (ema == 0) ? instant : ema * 0.7 + instant * 0.3
        task.speedBytesPerSecond = ema
        if total > 0 {
            task.progress = min(1.0, Double(received) / Double(total))
        }
        lastTick = now
        lastBytes = received
    }
}
