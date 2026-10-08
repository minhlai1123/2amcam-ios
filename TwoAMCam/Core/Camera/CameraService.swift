//
//  CameraService.swift
//  TwoAMCam
//
//  Quản lý AVCaptureSession trên dedicated background queue.
//  Điều phối FocusController, FlashController, CaptureController và vòng đời hệ thống.
//

import Foundation
import AVFoundation

public enum CameraServiceState {
    case uninitialized
    case unauthorized
    case configuring
    case running
    case interrupted(reason: String)
    case stopped
    case failed(String)
}

public protocol CameraServiceDelegate: AnyObject {
    func cameraService(_ service: CameraService, didChangeState state: CameraServiceState)
    func cameraService(_ service: CameraService, didUpdateFlashAvailability isAvailable: Bool)
}

public final class CameraService: NSObject {
    // MARK: - Properties
    public let session = AVCaptureSession()
    public private(set) var currentDevice: AVCaptureDevice?
    private var photoOutput: AVCapturePhotoOutput?

    public let focusController: FocusController
    public let flashController: FlashController
    public let captureController: CaptureController

    public weak var delegate: CameraServiceDelegate?

    public private(set) var state: CameraServiceState = .uninitialized {
        didSet {
            delegate?.cameraService(self, didChangeState: state)
        }
    }

    /// Background queue dành riêng cho AVCaptureSession để tránh block main thread
    private let sessionQueue = DispatchQueue(label: "com.twoamcam.camera.sessionQueue", qos: .userInitiated)

    // MARK: - Init & Deinit
    public init(
        focusController: FocusController = FocusController(),
        flashController: FlashController = FlashController(),
        captureController: CaptureController = CaptureController()
    ) {
        self.focusController = focusController
        self.flashController = flashController
        self.captureController = captureController
        super.init()

        setupNotifications()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        if session.isRunning {
            session.stopRunning()
        }
    }

    // MARK: - Session Lifecycle
    public func start() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            let authStatus = PermissionManager.shared.cameraAuthorizationStatus()
            guard authStatus == .authorized else {
                DispatchQueue.main.async {
                    self.state = .unauthorized
                }
                return
            }

            if self.session.inputs.isEmpty {
                self.configureSession()
            }

            if !self.session.isRunning {
                self.session.startRunning()
                DispatchQueue.main.async {
                    self.state = .running
                    self.checkAndUpdateFlash()
                }
                // Áp dụng focus mode ban đầu
                self.applyCurrentFocus()
            }
        }
    }

    public func stop() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
                DispatchQueue.main.async {
                    self.state = .stopped
                }
            }
        }
    }

    // MARK: - Configuration
    private func configureSession() {
        DispatchQueue.main.async {
            self.state = .configuring
        }

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .photo

        // Chọn camera sau (back wide angle)
        let deviceDiscoverySession = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera],
            mediaType: .video,
            position: .back
        )

        guard let camera = deviceDiscoverySession.devices.first else {
            DispatchQueue.main.async {
                self.state = .failed("Không tìm thấy camera sau phù hợp")
            }
            return
        }
        self.currentDevice = camera

        do {
            let input = try AVCaptureDeviceInput(device: camera)
            if session.canAddInput(input) {
                session.addInput(input)
            } else {
                DispatchQueue.main.async {
                    self.state = .failed("Không thể thêm camera input vào session")
                }
                return
            }
        } catch {
            DispatchQueue.main.async {
                self.state = .failed("Lỗi khởi tạo camera input: \(error.localizedDescription)")
            }
            return
        }

        let output = AVCapturePhotoOutput()
        if session.canAddOutput(output) {
            output.isHighResolutionCaptureEnabled = true
            session.addOutput(output)
            self.photoOutput = output
        } else {
            DispatchQueue.main.async {
                self.state = .failed("Không thể thêm photo output vào session")
            }
        }
    }

    // MARK: - Focus Management
    public func setFocusMode(_ mode: CameraFocusMode) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            _ = self.focusController.applyFocus(mode: mode, on: self.currentDevice)
        }
    }

    private func applyCurrentFocus() {
        _ = focusController.applyFocus(mode: focusController.currentMode, on: currentDevice)
    }

    // MARK: - Flash Management
    public func checkAndUpdateFlash() {
        let status = flashController.checkFlashStatus(for: currentDevice)
        let isAvailable: Bool
        switch status {
        case .available:
            isAvailable = true
        case .unavailable:
            isAvailable = false
        }
        DispatchQueue.main.async {
            self.delegate?.cameraService(self, didUpdateFlashAvailability: isAvailable)
        }
    }

    // MARK: - Capture Action
    public func capturePhoto(completion: @escaping (Result<Data, CaptureError>) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self = self else {
                completion(.failure(.sessionNotRunning))
                return
            }

            guard self.session.isRunning else {
                completion(.failure(.sessionNotRunning))
                return
            }

            guard let photoOutput = self.photoOutput else {
                completion(.failure(.outputUnavailable))
                return
            }

            // 1. Kiểm tra camera ready & cấu hình PhotoSettings
            let photoSettings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            photoSettings.isHighResolutionPhotoEnabled = true

            // 2. Kiểm tra flash capability và áp dụng hardware flash
            let supportedFlashModes = photoOutput.supportedFlashModes
            self.flashController.configureFlash(
                for: photoSettings,
                device: self.currentDevice,
                supportedFlashModes: supportedFlashModes
            )

            // 3. Áp dụng lại focus mode hiện tại để bảo đảm tiêu cự khóa chính xác
            self.applyCurrentFocus()

            // 4. Capture JPEG thật từ phần cứng
            self.captureController.capture(photoOutput: photoOutput, settings: photoSettings) { result in
                // 5. Trả JPEG về caller
                completion(result)
            }
        }
    }

    // MARK: - System Notifications & Lifecycle
    private func setupNotifications() {
        let center = NotificationCenter.default
        center.addObserver(
            self,
            selector: #selector(sessionWasInterrupted),
            name: .AVCaptureSessionWasInterrupted,
            object: session
        )
        center.addObserver(
            self,
            selector: #selector(sessionInterruptionEnded),
            name: .AVCaptureSessionInterruptionEnded,
            object: session
        )
        center.addObserver(
            self,
            selector: #selector(sessionRuntimeError),
            name: .AVCaptureSessionRuntimeError,
            object: session
        )
    }

    @objc private func sessionWasInterrupted(notification: Notification) {
        var reasonDescription = "Interrupted"
        if let userInfoValue = notification.userInfo?[AVCaptureSessionInterruptionReasonKey] as? AnyObject,
           let reasonIntegerValue = userInfoValue.integerValue,
           let reason = AVCaptureSession.InterruptionReason(rawValue: reasonIntegerValue) {
            switch reason {
            case .videoDeviceNotAvailableInBackground:
                reasonDescription = "App chạy ngầm, camera bị ngắt"
            case .audioDeviceInUseByAnotherClient:
                reasonDescription = "Audio in use"
            case .videoDeviceInUseByAnotherClient:
                reasonDescription = "Camera đang được ứng dụng khác sử dụng"
            case .videoDeviceNotAvailableWithMultipleForegroundApps:
                reasonDescription = "Chế độ đa cửa sổ không hỗ trợ camera"
            @unknown default:
                reasonDescription = "Nguyên nhân không xác định"
            }
        }
        DispatchQueue.main.async {
            self.state = .interrupted(reason: reasonDescription)
        }
    }

    @objc private func sessionInterruptionEnded(notification: Notification) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if !self.session.isRunning {
                self.session.startRunning()
            }
            DispatchQueue.main.async {
                self.state = .running
            }
        }
    }

    @objc private func sessionRuntimeError(notification: Notification) {
        guard let error = notification.userInfo?[AVCaptureSessionErrorKey] as? AVError else { return }
        if error.code == .mediaServicesWereReset {
            sessionQueue.async { [weak self] in
                guard let self = self else { return }
                if !self.session.isRunning {
                    self.session.startRunning()
                }
            }
        }
        DispatchQueue.main.async {
            self.state = .failed("Runtime error: \(error.localizedDescription)")
        }
    }
}
