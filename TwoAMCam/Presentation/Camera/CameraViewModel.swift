//
//  CameraViewModel.swift
//  TwoAMCam
//
//  ViewModel cho Camera UI, điều phối hành động từ người dùng và lắng nghe CameraService,
//  FilmPipeline, DailyRollStorage và PhotoLibraryExporter.
//

import Foundation
import Combine
import AVFoundation
import UIKit
import SwiftUI

@MainActor
public final class CameraViewModel: ObservableObject, CameraServiceDelegate {
    @Published public var focusMode: CameraFocusMode = .portrait
    @Published public var isFlashAvailable: Bool = true
    @Published public var isCapturing: Bool = false
    @Published public var serviceState: CameraServiceState = .uninitialized
    @Published public var latestPhoto: LocalPhoto? = nil
    @Published public var dailyRolls: [DailyRoll] = []
    @Published public var showingDailyRolls: Bool = false
    @Published public var selectedViewerPhoto: LocalPhoto? = nil
    @Published public var showFlashFeedback: Bool = false
    @Published public var alertMessage: String? = nil

    public var statusMessage: String {
        switch serviceState {
        case .uninitialized: return "Chưa khởi tạo"
        case .unauthorized: return "Chưa cấp quyền Camera"
        case .configuring: return "Đang cấu hình..."
        case .running: return "Sẵn sàng"
        case .interrupted(let reason): return reason
        case .stopped: return "Đã dừng"
        case .failed(let err): return err
        }
    }

    public let cameraService: CameraService

    public init(cameraService: CameraService = CameraService()) {
        self.cameraService = cameraService
        self.cameraService.delegate = self
        loadDailyRolls()
    }

    public func onAppear() {
        PermissionManager.shared.requestCameraPermission { [weak self] granted in
            guard let self = self else { return }
            if granted {
                self.cameraService.start()
            } else {
                self.serviceState = .unauthorized
            }
        }
        loadDailyRolls()
    }

    public func onDisappear() {
        cameraService.stop()
    }

    public func selectFocusMode(_ mode: CameraFocusMode) {
        guard focusMode != mode else { return }
        self.focusMode = mode
        cameraService.setFocusMode(mode)
        triggerHaptic(style: .light)
    }

    public func triggerShutter() {
        guard !isCapturing else { return }
        self.isCapturing = true

        // Haptic feedback khi bấm chụp
        triggerHaptic(style: .medium)

        // Phản hồi flash UI nhẹ nhàng (150ms) đồng bộ với cú chớp phần cứng
        withAnimation(.easeOut(duration: 0.15)) {
            self.showFlashFeedback = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.easeIn(duration: 0.15)) {
                self.showFlashFeedback = false
            }
        }

        cameraService.capturePhoto { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }

                switch result {
                case .success(let photoData):
                    FilmPipeline.shared.process(rawJpegData: photoData) { [weak self] output in
                        guard let self = self else { return }
                        self.isCapturing = false

                        do {
                            let savedPhoto = try DailyRollStorage.shared.savePhoto(jpegData: output.processedData)
                            self.latestPhoto = savedPhoto
                            self.loadDailyRolls()
                            self.triggerHaptic(style: .soft)
                        } catch {
                            self.alertMessage = "Lỗi lưu ảnh: \(error.localizedDescription)"
                        }
                    }

                case .failure(let error):
                    self.isCapturing = false
                    self.alertMessage = "Chụp thất bại: \(error.localizedDescription)"
                }
            }
        }
    }

    public func loadDailyRolls() {
        let rolls = DailyRollStorage.shared.getDailyRolls()
        self.dailyRolls = rolls
        if let firstRoll = rolls.first, let firstPhoto = firstRoll.photos.first {
            self.latestPhoto = firstPhoto
        }
    }

    public func deletePhoto(_ photo: LocalPhoto) {
        do {
            try DailyRollStorage.shared.deletePhoto(photo)
            loadDailyRolls()
            if selectedViewerPhoto?.id == photo.id {
                selectedViewerPhoto = nil
            }
        } catch {
            alertMessage = "Không thể xóa ảnh: \(error.localizedDescription)"
        }
    }

    public func exportPhoto(_ photo: LocalPhoto, completion: @escaping (Bool, String) -> Void) {
        PhotoLibraryExporter.shared.exportPhoto(photo) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    completion(true, "Đã lưu vào Thư viện ảnh")
                case .failure(let error):
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    private func triggerHaptic(style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }

    // MARK: - CameraServiceDelegate
    nonisolated public func cameraService(_ service: CameraService, didChangeState state: CameraServiceState) {
        Task { @MainActor in
            self.serviceState = state
        }
    }

    nonisolated public func cameraService(_ service: CameraService, didUpdateFlashAvailability isAvailable: Bool) {
        Task { @MainActor in
            self.isFlashAvailable = isAvailable
        }
    }
}
