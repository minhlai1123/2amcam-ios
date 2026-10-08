//
//  CameraPlaceholderView.swift
//  TwoAMCam
//
//  Giao diện tối thiểu cho Phase 1: Kiểm thử Camera Preview, Focus locked, Hardware Flash và Shutter.
//

import SwiftUI

public struct CameraPlaceholderView: View {
    @StateObject private var viewModel = CameraViewModel()

    public init() {}

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch viewModel.serviceState {
            case .unauthorized:
                VStack(spacing: 16) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.gray)
                    Text("Cần cấp quyền Camera")
                        .font(.headline)
                        .foregroundColor(.white)
                    Text("Vui lòng mở Cài đặt và bật quyền Camera để sử dụng 2AM Cam.")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

            default:
                // Camera Preview thật
                CameraPreviewView(session: viewModel.cameraService.session)
                    .ignoresSafeArea()

                // Overlay điều khiển tối thiểu Phase 1
                VStack {
                    // Header Bar: Flash Indicator & Status
                    HStack {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(viewModel.isFlashAvailable ? Color.yellow : Color.red)
                                .frame(width: 8, height: 8)
                            Text(viewModel.isFlashAvailable ? "FLASH READY" : "NO FLASH")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.6))
                        .cornerRadius(12)

                        Spacer()

                        Text(viewModel.statusMessage)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white.opacity(0.9))
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.5))
                            .cornerRadius(8)
                    }
                    .padding(.top, 16)
                    .padding(.horizontal, 16)

                    Spacer()

                    // Footer Controls: Mode Selector & Shutter Button
                    VStack(spacing: 20) {
                        // Mode Switcher: Portrait vs Group
                        HStack(spacing: 12) {
                            ForEach(CameraFocusMode.allCases, id: \.self) { mode in
                                Button(action: {
                                    viewModel.selectFocusMode(mode)
                                }) {
                                    Text(mode.rawValue)
                                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                                        .padding(.vertical, 8)
                                        .padding(.horizontal, 16)
                                        .background(viewModel.focusMode == mode ? Color.yellow : Color.white.opacity(0.2))
                                        .foregroundColor(viewModel.focusMode == mode ? Color.black : Color.white)
                                        .cornerRadius(20)
                                }
                            }
                        }

                        // Shutter Button to bản
                        Button(action: {
                            viewModel.triggerShutter()
                        }) {
                            ZStack {
                                Circle()
                                    .stroke(Color.white, lineWidth: 4)
                                    .frame(width: 76, height: 76)
                                Circle()
                                    .fill(viewModel.isCapturing ? Color.gray : Color.white)
                                    .frame(width: 64, height: 64)
                            }
                        }
                        .disabled(viewModel.isCapturing)
                        .padding(.bottom, 24)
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
    }
}
