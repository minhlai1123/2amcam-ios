//
//  FocusController.swift
//  TwoAMCam
//
//  Quản lý khóa tiêu cự (Fixed / Zone Focus) cho Portrait và Group modes.
//  Thiết kế theo hướng có thể hiệu chỉnh (calibrated) và fallback an toàn.
//

import Foundation
import AVFoundation

public enum CameraFocusMode: String, CaseIterable {
    case portrait = "PORTRAIT"
    case group = "GROUP"
}

public struct FocusCalibration {
    /// Giá trị lensPosition chuẩn hóa từ 0.0 (gần nhất) đến 1.0 (vô cực).
    /// Portrait benchmark: ~0.65 tương đương 0.8m - 1.2m
    public var portraitLensPosition: Float
    /// Group benchmark: ~0.38 tương đương 2.0m - 3.0m
    public var groupLensPosition: Float

    public init(
        portraitLensPosition: Float = 0.65,
        groupLensPosition: Float = 0.38
    ) {
        self.portraitLensPosition = max(0.0, min(1.0, portraitLensPosition))
        self.groupLensPosition = max(0.0, min(1.0, groupLensPosition))
    }

    public static let `default` = FocusCalibration()
}

public enum FocusError: Error, LocalizedError {
    case deviceLockFailed(Error)
    case unsupportedCustomLensPosition
    case deviceUnavailable

    public var errorDescription: String? {
        switch self {
        case .deviceLockFailed(let error):
            return "Không thể khóa cấu hình camera: \(error.localizedDescription)"
        case .unsupportedCustomLensPosition:
            return "Thiết bị không hỗ trợ custom lensPosition, đã fallback sang autofocus"
        case .deviceUnavailable:
            return "Thiết bị camera không khả dụng"
        }
    }
}

public final class FocusController {
    public var calibration: FocusCalibration
    public private(set) var currentMode: CameraFocusMode = .portrait
    public private(set) var isFocusLocked: Bool = false

    public init(calibration: FocusCalibration = .default) {
        self.calibration = calibration
    }

    /// Áp dụng khoảng lấy nét cố định tương ứng với mode được chọn.
    /// - Parameters:
    ///   - mode: Portrait hoặc Group
    ///   - device: AVCaptureDevice hiện tại
    /// - Returns: Result biểu thị thành công hoặc lỗi fallback
    @discardableResult
    public func applyFocus(mode: CameraFocusMode, on device: AVCaptureDevice?) -> Result<Void, FocusError> {
        guard let device = device else {
            return .failure(.deviceUnavailable)
        }

        self.currentMode = mode

        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }

            // Kiểm tra khả năng hỗ trợ custom lens position trên phần cứng
            if device.isLockingFocusWithCustomLensPositionSupported {
                let targetLensPosition: Float
                switch mode {
                case .portrait:
                    targetLensPosition = calibration.portraitLensPosition
                case .group:
                    targetLensPosition = calibration.groupLensPosition
                }

                // Khóa tiêu cự ở vị trí định sẵn, không quét AF
                device.setFocusModeLocked(lensPosition: targetLensPosition, completionHandler: nil)
                self.isFocusLocked = true
                return .success(())
            } else {
                // Fallback an toàn nếu thiết bị không hỗ trợ locked lens position
                if device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusMode = .continuousAutoFocus
                } else if device.isFocusModeSupported(.autoFocus) {
                    device.focusMode = .autoFocus
                }
                self.isFocusLocked = false
                return .failure(.unsupportedCustomLensPosition)
            }
        } catch {
            return .failure(.deviceLockFailed(error))
        }
    }
}
