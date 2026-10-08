//
//  FlashController.swift
//  TwoAMCam
//
//  Quản lý kiểm tra và kích hoạt đèn Flash phần cứng khi chụp ảnh.
//  Bảo đảm an toàn phần cứng, xử lý graceful fallback nếu không có flash hoặc pin yếu/nhiệt độ cao.
//

import Foundation
import AVFoundation

public enum FlashHardwareStatus {
    case available
    case unavailable(reason: String)
}

public final class FlashController {

    public init() {}

    /// Kiểm tra tính sẵn sàng của đèn Flash phần cứng
    public func checkFlashStatus(for device: AVCaptureDevice?) -> FlashHardwareStatus {
        guard let device = device else {
            return .unavailable(reason: "Camera device không khả dụng")
        }

        guard device.hasFlash else {
            return .unavailable(reason: "Thiết bị không trang bị đèn Flash phần cứng")
        }

        guard device.isFlashAvailable else {
            return .unavailable(reason: "Flash tạm thời bị hệ điều hành khóa (pin yếu, nhiệt độ cao hoặc đang dùng torch)")
        }

        return .available
    }

    /// Cấu hình flashMode cho AVCapturePhotoSettings trước khi chụp
    /// - Parameters:
    ///   - settings: AVCapturePhotoSettings chuẩn bị gửi cho photoOutput
    ///   - device: AVCaptureDevice hiện tại
    ///   - supportedFlashModes: Các chế độ flash mà AVCapturePhotoOutput hỗ trợ
    /// - Returns: true nếu flash đã được kích hoạt thành công, false nếu phải fallback sang tắt flash
    @discardableResult
    public func configureFlash(
        for settings: AVCapturePhotoSettings,
        device: AVCaptureDevice?,
        supportedFlashModes: [AVCaptureDevice.FlashMode]
    ) -> Bool {
        let status = checkFlashStatus(for: device)

        switch status {
        case .available:
            if supportedFlashModes.contains(.on) {
                settings.flashMode = .on
                return true
            } else {
                settings.flashMode = .off
                return false
            }
        case .unavailable:
            // Không bao giờ ép .on khi phần cứng không cho phép để tránh crash
            settings.flashMode = .off
            return false
        }
    }
}
