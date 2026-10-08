//
//  FullscreenPhotoView.swift
//  TwoAMCam
//
//  Màn hình xem ảnh toàn màn hình tối giản: Nền đen, hiển thị trung tâm,
//  hỗ trợ nút xuất sang Thư viện ảnh (Export) và nút xóa ảnh (Delete).
//

import SwiftUI

public struct FullscreenPhotoView: View {
    public let photo: LocalPhoto
    public let onDismiss: () -> Void
    public let onExport: (LocalPhoto) -> Void
    public let onDelete: (LocalPhoto) -> Void

    @State private var showingDeleteConfirmation = false
    @State private var exportToast: String? = nil

    public init(
        photo: LocalPhoto,
        onDismiss: @escaping () -> Void,
        onExport: @escaping (LocalPhoto) -> Void,
        onDelete: @escaping (LocalPhoto) -> Void
    ) {
        self.photo = photo
        self.onDismiss = onDismiss
        self.onExport = onExport
        self.onDelete = onDelete
    }

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Ảnh hiển thị toàn màn hình giữ nguyên tỉ lệ
            if let image = UIImage(contentsOfFile: photo.fileURL.path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .ignoresSafeArea()
            } else {
                Text("Không thể tải ảnh")
                    .foregroundColor(.gray)
                    .font(.subheadline)
            }

            // Thanh điều hướng trên cùng
            VStack {
                HStack {
                    Button(action: onDismiss) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(12)
                            .background(Color.black.opacity(0.6))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("Quay lại")

                    Spacer()

                    Text(photo.dateKey)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.8))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.5))
                        .cornerRadius(12)

                    Spacer()

                    Button(action: {
                        onExport(photo)
                    }) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(12)
                            .background(Color.black.opacity(0.6))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("Lưu vào Thư viện ảnh")
                }
                .padding(.top, 16)
                .padding(.horizontal, 16)

                Spacer()

                // Thanh điều khiển dưới cùng: Nút Xóa
                HStack {
                    Spacer()
                    Button(action: {
                        showingDeleteConfirmation = true
                    }) {
                        Image(systemName: "trash")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(.red.opacity(0.9))
                            .padding(12)
                            .background(Color.black.opacity(0.6))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("Xóa ảnh")
                }
                .padding(.bottom, 24)
                .padding(.horizontal, 20)
            }
        }
        .confirmationDialog(
            "Xác nhận xóa bức ảnh này khỏi Daily Roll?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Xóa ảnh", role: .destructive) {
                onDelete(photo)
            }
            Button("Hủy", role: .cancel) {}
        }
    }
}
