import Foundation
import Photos

/// 相册保存服务：只申请“添加”权限（最小必要授权），不读取用户相册。
struct PhotoLibraryService {
    enum PhotoError: LocalizedError {
        case notAuthorized
        case saveFailed(String)

        var errorDescription: String? {
            switch self {
            case .notAuthorized: return "没有相册写入权限。请在系统设置中允许「添加照片」。"
            case .saveFailed(let message): return message
            }
        }
    }

    func ensureAuthorization() async throws {
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        switch status {
        case .authorized, .limited:
            return
        case .denied, .restricted:
            throw PhotoError.notAuthorized
        case .notDetermined:
            let requested = await withCheckedContinuation { continuation in
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { newStatus in
                    continuation.resume(returning: newStatus)
                }
            }
            guard requested == .authorized || requested == .limited else {
                throw PhotoError.notAuthorized
            }
        @unknown default:
            throw PhotoError.notAuthorized
        }
    }

    func saveVideo(at fileURL: URL) async throws {
        try await ensureAuthorization()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .video, fileURL: fileURL, options: nil)
            } completionHandler: { success, error in
                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: PhotoError.saveFailed(error?.localizedDescription ?? "保存失败。"))
                }
            }
        }
    }
}
