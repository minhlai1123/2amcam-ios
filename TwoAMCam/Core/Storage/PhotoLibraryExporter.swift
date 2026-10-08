//
//  PhotoLibraryExporter.swift
//  TwoAMCam
//
//  Quản lý xuất ảnh từ Daily Roll cục bộ sang Thư viện ảnh hệ thống (Apple Photos).
//  Tuân thủ Photos framework, xử lý quyền hạn đầy đủ và không gây ảnh hưởng tới local storage.
//

import Foundation
import Photos

public enum PhotoLibraryError: Error, LocalizedError {
    case permissionDenied
    case saveFailed(Error)
    case fileUnavailable

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Quyền truy cập Thư viện ảnh bị từ chối"
        case .saveFailed(let error):
            return "Không thể lưu vào Thư viện ảnh: \(error.localizedDescription)"
        case .fileUnavailable:
            return "File ảnh cục bộ không tồn tại"
        }
    }
}

public final class PhotoLibraryExporter {
    public static let shared = PhotoLibraryExporter()

    private init() {}

    /// Kiểm tra trạng thái cấp quyền Thư viện ảnh (Add Only)
    public func checkAuthorizationStatus() -> PHAuthorizationStatus {
        if #available(iOS 14, *) {
            return PHPhotoLibrary.authorizationStatus(for: .addOnly)
        } else {
            return PHPhotoLibrary.authorizationStatus()
        }
    }

    /// Xuất một ảnh LocalPhoto sang Apple Photos
    public func exportPhoto(_ photo: LocalPhoto, completion: @escaping (Result<Void, PhotoLibraryError>) -> Void) {
        guard FileManager.default.fileExists(atPath: photo.fileURL.path) else {
            completion(.failure(.fileUnavailable))
            return
        }

        let performSave = {
            PHPhotoLibrary.shared().performChanges({
                let creationRequest = PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: photo.fileURL)
                creationRequest?.creationDate = photo.createdAt
            }) { success, error in
                DispatchQueue.main.async {
                    if success {
                        completion(.success(()))
                    } else {
                        completion(.failure(.saveFailed(error ?? NSError(domain: "PhotoLibraryExporter", code: -1))))
                    }
                }
            }
        }

        let status = checkAuthorizationStatus()
        switch status {
        case .authorized, .limited:
            performSave()

        case .notDetermined:
            if #available(iOS 14, *) {
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { newStatus in
                    DispatchQueue.main.async {
                        if newStatus == .authorized || newStatus == .limited {
                            performSave()
                        } else {
                            completion(.failure(.permissionDenied))
                        }
                    }
                }
            } else {
                PHPhotoLibrary.requestAuthorization { newStatus in
                    DispatchQueue.main.async {
                        if newStatus == .authorized {
                            performSave()
                        } else {
                            completion(.failure(.permissionDenied))
                        }
                    }
                }
            }

        case .denied, .restricted:
            completion(.failure(.permissionDenied))

        @unknown default:
            completion(.failure(.permissionDenied))
        }
    }
}
