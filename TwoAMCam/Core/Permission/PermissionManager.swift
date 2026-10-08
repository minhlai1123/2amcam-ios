//
//  PermissionManager.swift
//  TwoAMCam
//
//  Quản lý kiểm tra và yêu cầu quyền truy cập Camera trên iOS.
//

import Foundation
import AVFoundation

public enum CameraAuthorizationStatus {
    case authorized
    case notDetermined
    case denied
    case restricted
}

public final class PermissionManager {
    public static let shared = PermissionManager()

    private init() {}

    public func cameraAuthorizationStatus() -> CameraAuthorizationStatus {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return .authorized
        case .notDetermined:
            return .notDetermined
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .denied
        }
    }

    public func requestCameraPermission(completion: @escaping (Bool) -> Void) {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    completion(granted)
                }
            }
        case .denied, .restricted:
            completion(false)
        @unknown default:
            completion(false)
        }
    }
}
