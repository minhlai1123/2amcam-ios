//
//  CameraView.swift
//  TwoAMCam
//
//  Màn hình chính của ứng dụng: Viewfinder chiếm trọn màn hình, Dark Minimalist UI,
//  Shutter to bản nổi bật, chuyển mode Portrait/Group tức thì và truy cập nhanh Daily Rolls.
//

import SwiftUI

public struct CameraView: View {
    @StateObject private var viewModel = CameraViewModel()

    public init() {}

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch viewModel.serviceState {
            case .unauthorized:
                // Trạng thái yêu cầu cấp quyền Camera
                VStack(spacing: 16) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 44))
                        .foregroundColor(.gray)
                    Text("CẦN QUYỀN TRUY CẬP CAMERA")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                    Text("2AM Cam hoạt động hoàn toàn offline để chụp ảnh flash trực tiếp trong bóng đêm.")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

            case .failed(let reason):
                // Trạng thái camera không khả dụng
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 36))
                        .foregroundColor(.yellow)
                    Text("CAMERA KHÔNG KHẢ DỤNG")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                    Text(reason)
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

            default:
                // Camera Native Viewfinder thật
                CameraPreviewView(session: viewModel.cameraService.session)
                    .ignoresSafeArea()

                // Phản hồi chớp trắng (Capture Flash Feedback)
                if viewModel.showFlashFeedback {
                    Color.white.opacity(0.85)
                        .ignoresSafeArea()
                        .transition(.opacity)
                }

                // Giao diện điều khiển tối giản
                VStack {
                    // Header Bar: Cảnh báo flash nếu phần cứng không hỗ trợ
                    HStack {
                        if !viewModel.isFlashAvailable {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color.red)
                                    .frame(width: 6, height: 6)
                                Text("FLASH KHÔNG KHẢ DỤNG")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.9))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(10)
                        }

                        Spacer()
                    }
                    .padding(.top, 16)
                    .padding(.horizontal, 20)

                    Spacer()

                    // Footer Bar: Mode Selector, Shutter & Daily Rolls Entry
                    VStack(spacing: 24) {
                        // Mode Selector: Portrait vs Group
                        HStack(spacing: 16) {
                            ForEach(CameraFocusMode.allCases, id: \.self) { mode in
                                Button(action: {
                                    viewModel.selectFocusMode(mode)
                                }) {
                                    Text(mode.rawValue)
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundColor(viewModel.focusMode == mode ? .black : .white.opacity(0.8))
                                        .padding(.vertical, 7)
                                        .padding(.horizontal, 16)
                                        .background(viewModel.focusMode == mode ? Color.white : Color.black.opacity(0.4))
                                        .clipShape(Capsule())
                                }
                                .accessibilityLabel("Chế độ \(mode.rawValue)")
                            }
                        }

                        // Bottom Action Row: Latest Photo Thumbnail | Shutter Button | Rolls Button
                        HStack(alignment: .center) {
                            // Góc dưới trái: Thumbnail ảnh vừa chụp
                            Button(action: {
                                viewModel.showingDailyRolls = true
                            }) {
                                ZStack {
                                    Circle()
                                        .fill(Color.black.opacity(0.5))
                                        .frame(width: 48, height: 48)

                                    if let photo = viewModel.latestPhoto,
                                       let image = UIImage(contentsOfFile: photo.fileURL.path) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 44, height: 44)
                                            .clipShape(Circle())
                                            .overlay(Circle().stroke(Color.white.opacity(0.6), lineWidth: 1.5))
                                    } else {
                                        Image(systemName: "film")
                                            .font(.system(size: 18))
                                            .foregroundColor(.white.opacity(0.8))
                                    }
                                }
                            }
                            .accessibilityLabel("Mở cuộn phim Daily Rolls")
                            .frame(width: 60)

                            Spacer()

                            // Trung tâm: Shutter Button lớn nổi bật
                            Button(action: {
                                viewModel.triggerShutter()
                            }) {
                                ZStack {
                                    Circle()
                                        .stroke(Color.white, lineWidth: 4)
                                        .frame(width: 80, height: 80)

                                    Circle()
                                        .fill(viewModel.isCapturing ? Color.gray.opacity(0.6) : Color.white)
                                        .frame(width: 66, height: 66)
                                }
                                .scaleEffect(viewModel.isCapturing ? 0.94 : 1.0)
                                .animation(.easeOut(duration: 0.15), value: viewModel.isCapturing)
                            }
                            .disabled(viewModel.isCapturing)
                            .accessibilityLabel("Nút chụp ảnh")

                            Spacer()

                            // Góc dưới phải: Nút ROLLS
                            Button(action: {
                                viewModel.showingDailyRolls = true
                            }) {
                                Text("ROLLS")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 12)
                                    .background(Color.black.opacity(0.5))
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 1))
                            }
                            .accessibilityLabel("Xem danh sách cuộn phim")
                            .frame(width: 60)
                        }
                        .padding(.horizontal, 28)
                        .padding(.bottom, 28)
                    }
                }
            }
        }
        .onAppear {
            viewModel.onAppear()
        }
        .onDisappear {
            viewModel.onDisappear()
        }
        .fullScreenCover(isPresented: $viewModel.showingDailyRolls) {
            DailyRollsView(viewModel: viewModel) {
                viewModel.showingDailyRolls = false
            }
        }
        .alert(isPresented: Binding(
            get: { viewModel.alertMessage != nil },
            set: { if !$0 { viewModel.alertMessage = nil } }
        )) {
            Alert(
                title: Text("Thông báo"),
                message: Text(viewModel.alertMessage ?? ""),
                dismissButton: .default(Text("OK"))
            )
        }
    }
}
