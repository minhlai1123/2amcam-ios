//
//  CaptureController.swift
//  TwoAMCam
//
//  Quản lý quy trình chụp ảnh và nhận buffer JPEG thô từ AVCapturePhotoOutput.
//  Ngăn chặn shutter spam, giải phóng bộ nhớ ngay sau khi truyền dữ liệu.
//

import Foundation
import AVFoundation

public enum CaptureError: Error, LocalizedError {
    case captureInProgress
    case outputUnavailable
    case hardwareCaptureFailed(Error)
    case emptyImageData
    case sessionNotRunning

    public var errorDescription: String? {
        switch self {
        case .captureInProgress:
            return "Đang trong quá trình chụp, vui lòng không bấm liên tục"
        case .outputUnavailable:
            return "PhotoOutput không sẵn sàng"
        case .hardwareCaptureFailed(let error):
            return "Lỗi phần cứng khi chụp: \(error.localizedDescription)"
        case .emptyImageData:
            return "Dữ liệu ảnh JPEG trả về rỗng"
        case .sessionNotRunning:
            return "Camera session chưa chạy"
        }
    }
}

public final class CaptureController: NSObject {
    private var inFlightCompletion: ((Result<Data, CaptureError>) -> Void)?
    public private(set) var isCapturing: Bool = false
    private let lockQueue = DispatchQueue(label: "com.twoamcam.capture.lockQueue")

    /// Bắt đầu chụp ảnh với cấu hình settings được cung cấp
    public func capture(
        photoOutput: AVCapturePhotoOutput,
        settings: AVCapturePhotoSettings,
        completion: @escaping (Result<Data, CaptureError>) -> Void
    ) {
        var shouldProceed = false
        lockQueue.sync {
            if !self.isCapturing {
                self.isCapturing = true
                self.inFlightCompletion = completion
                shouldProceed = true
            }
        }

        guard shouldProceed else {
            completion(.failure(.captureInProgress))
            return
        }

        // Bắt đầu chụp qua delegate
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    private func finishCapture(with result: Result<Data, CaptureError>) {
        var completionToCall: ((Result<Data, CaptureError>) -> Void)?
        lockQueue.sync {
            completionToCall = self.inFlightCompletion
            self.inFlightCompletion = nil
            self.isCapturing = false
        }
        completionToCall?(result)
    }
}

// MARK: - AVCapturePhotoCaptureDelegate
extension CaptureController: AVCapturePhotoCaptureDelegate {
    public func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error = error {
            finishCapture(with: .failure(.hardwareCaptureFailed(error)))
            return
        }

        guard let photoData = photo.fileDataRepresentation() else {
            finishCapture(with: .failure(.emptyImageData))
            return
        }

        // Trả về dữ liệu JPEG nguyên bản cho caller, không retain buffer
        finishCapture(with: .success(photoData))
    }
}
