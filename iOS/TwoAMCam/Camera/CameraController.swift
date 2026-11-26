import AVFoundation
import UIKit
import Combine

/// Owns the AVCaptureSession. Always shoots with flash forced on and the
/// lens locked at a fixed focus position for the current CameraMode — no
/// continuous AF hunting in the dark.
final class CameraController: NSObject, ObservableObject {
    let session = AVCaptureSession()

    @Published var mode: CameraMode = .portrait {
        didSet { applyFocus(for: mode) }
    }
    @Published var isSessionRunning = false
    @Published var lastCapturedImage: UIImage?

    private let photoOutput = AVCapturePhotoOutput()
    private var device: AVCaptureDevice?
    private let sessionQueue = DispatchQueue(label: "twoamcam.session.queue")

    func configure() {
        sessionQueue.async {
            self.session.beginConfiguration()
            self.session.sessionPreset = .photo

            guard
                let device = AVCaptureDevice.default(.builtinWideAngleCamera, for: .video, position: .back),
                let input = try? AVCaptureDeviceInput(device: device),
                self.session.canAddInput(input)
            else {
                self.session.commitConfiguration()
                return
            }
            self.device = device
            self.session.addInput(input)

            if self.session.canAddOutput(self.photoOutput) {
                self.session.addOutput(self.photoOutput)
            }

            self.session.commitConfiguration()
            self.session.startRunning()

            DispatchQueue.main.async {
                self.isSessionRunning = self.session.isRunning
                self.applyFocus(for: self.mode)
            }
        }
    }

    func stop() {
        sessionQueue.async {
            self.session.stopRunning()
        }
    }

    /// Locks focus at the preset lens position for the given mode. Called on
    /// mode switch and once the session first starts.
    private func applyFocus(for mode: CameraMode) {
        sessionQueue.async {
            guard let device = self.device else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusModeSupported(.locked) {
                    device.setFocusModeLocked(lensPosition: mode.lensPosition, completionHandler: nil)
                }
                // Force flash torch off (we use the still-flash, not a torch)
                if device.hasTorch, device.isTorchModeSupported(.off) {
                    device.torchMode = .off
                }
                device.unlockForConfiguration()
            } catch {
                print("Focus lock failed: \(error)")
            }
        }
    }

    /// Always fires flash. The disposable-camera look depends on it.
    func capturePhoto() {
        // Haptic feedback (cảm giác cơ học khi bấm máy phim)
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.prepare()
        generator.impactOccurred()
        
        var settings = AVCapturePhotoSettings()
        
        // Auto-Flash Smart Trigger: Kiểm tra độ sáng qua ISO của camera
        // Nếu môi trường tối (ISO > 250), ép bật Flash (Force On)
        // Nếu đủ sáng, để Auto
        let currentISO = device?.iso ?? 0
        let isDarkEnvironment = currentISO > 250
        
        if isDarkEnvironment, photoOutput.supportedFlashModes.contains(.on) {
            settings.flashMode = .on
        } else if photoOutput.supportedFlashModes.contains(.auto) {
            settings.flashMode = .auto
        } else if photoOutput.supportedFlashModes.contains(.on) {
            settings.flashMode = .on
        }
        settings.isHighResolutionPhotoEnabled = false
        photoOutput.capturePhoto(with: settings, delegate: self)
    }
}

extension CameraController: AVCapturePhotoCaptureDelegate {
    @Published var isDoubleExposureEnabled = false
    private var pendingDoubleExposureImage: UIImage?

    func photoOutput(_ output: AVCapturePhotoOutput,
                      didFinishProcessingPhoto photo: AVCapturePhoto,
                      error: Error?) {
        guard error == nil,
              let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            print("Capture failed: \(error?.localizedDescription ?? "unknown")")
            return
        }

        // Logic Chụp chồng hình (Double Exposure)
        if isDoubleExposureEnabled {
            if let firstImage = pendingDoubleExposureImage {
                // Trộn ảnh (Blend) bằng Screen Blend Mode
                let blended = blendDoubleExposure(first: firstImage, second: image)
                self.pendingDoubleExposureImage = nil // Reset cho lần chụp sau
                
                ImageProcessor.shared.process(blended) { [weak self] graded in
                    DispatchQueue.main.async {
                        self?.lastCapturedImage = graded
                        PhotoStore.shared.save(graded)
                    }
                }
            } else {
                // Lưu lại ảnh đầu tiên, chờ ảnh thứ 2
                self.pendingDoubleExposureImage = image
                
                // Rung nhẹ báo hiệu đã lưu lớp 1
                DispatchQueue.main.async {
                    let generator = UIImpactFeedbackGenerator(style: .rigid)
                    generator.impactOccurred()
                }
            }
        } else {
            // Chụp bình thường
            ImageProcessor.shared.process(image) { [weak self] graded in
                DispatchQueue.main.async {
                    self?.lastCapturedImage = graded
                    PhotoStore.shared.save(graded)
                }
            }
        }
    }
    
    private func blendDoubleExposure(first: UIImage, second: UIImage) -> UIImage {
        // Sử dụng CoreGraphics với chế độ Screen Blend Mode
        let format = UIGraphicsImageRendererFormat()
        format.scale = first.scale
        let renderer = UIGraphicsImageRenderer(size: first.size, format: format)
        
        return renderer.image { ctx in
            first.draw(at: .zero)
            // Screen mode giúp giữ lại vùng sáng của cả 2 ảnh, tạo hiệu ứng mờ ảo đè lên nhau
            second.draw(at: .zero, blendMode: .screen, alpha: 0.8)
        }
    }
}
