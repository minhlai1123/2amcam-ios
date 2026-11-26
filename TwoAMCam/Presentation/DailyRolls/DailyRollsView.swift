//
//  DailyRollsView.swift
//  TwoAMCam
//
//  Màn hình cuộn phim theo ngày (Daily Rolls): Dark theme tối giản,
//  sắp xếp ngày mới nhất lên đầu, lazy thumbnail decoding tiết kiệm RAM.
//

import SwiftUI
import ImageIO

public struct DailyRollsView: View {
    @ObservedObject public var viewModel: CameraViewModel
    public let onDismiss: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4)
    ]

    public init(viewModel: CameraViewModel, onDismiss: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onDismiss = onDismiss
    }

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                // Header Bar
                HStack {
                    Text("DAILY ROLLS")
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                        .tracking(2)

                    Spacer()

                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(10)
                            .background(Color.white.opacity(0.15))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("Đóng Daily Rolls")
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 12)

                Divider()
                    .background(Color.white.opacity(0.1))

                // Danh sách cuộn phim theo ngày
                if viewModel.dailyRolls.isEmpty {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "film")
                            .font(.system(size: 40))
                            .foregroundColor(.gray.opacity(0.6))
                        Text("Chưa có ảnh nào trong cuộn phim")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 24) {
                            ForEach(viewModel.dailyRolls) { roll in
                                VStack(alignment: .leading, spacing: 8) {
                                    // Tiêu đề ngày
                                    HStack {
                                        Text(roll.dateKey)
                                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                                            .foregroundColor(.white.opacity(0.8))
                                        Spacer()
                                        Text("\(roll.photoCount) ảnh")
                                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                                            .foregroundColor(.gray)
                                    }
                                    .padding(.horizontal, 16)

                                    // Lưới ảnh 3 cột
                                    LazyVGrid(columns: columns, spacing: 4) {
                                        ForEach(roll.photos) { photo in
                                            ThumbnailCell(photo: photo) {
                                                viewModel.selectedViewerPhoto = photo
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 4)
                                }
                            }
                        }
                        .padding(.vertical, 16)
                    }
                }
            }
        }
        .fullScreenCover(item: $viewModel.selectedViewerPhoto) { photo in
            FullscreenPhotoView(
                photo: photo,
                onDismiss: {
                    viewModel.selectedViewerPhoto = nil
                },
                onExport: { p in
                    viewModel.exportPhoto(p) { success, msg in
                        viewModel.alertMessage = msg
                    }
                },
                onDelete: { p in
                    viewModel.deletePhoto(p)
                }
            )
        }
    }
}

/// Thumbnail cell tạo ảnh thu nhỏ nhanh qua CGImageSource, tránh decode full 12MP vào RAM
private struct ThumbnailCell: View {
    let photo: LocalPhoto
    let onTap: () -> Void

    @State private var thumbnail: UIImage? = nil

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Color.black.opacity(0.8)

                if let img = thumbnail {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .clipped()
                } else {
                    Color.white.opacity(0.08)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipped()
        }
        .accessibilityLabel("Xem ảnh ngày \(photo.dateKey)")
        .onAppear {
            loadThumbnail()
        }
    }

    private func loadThumbnail() {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let imageSource = CGImageSourceCreateWithURL(photo.fileURL as CFURL, nil) else { return }
            let options: [CFString: Any] = [
                kCGImageSourceThumbnailMaxPixelSize: 300 as NSNumber,
                kCGImageSourceCreateThumbnailFromImageAlways: true as NSNumber,
                kCGImageSourceCreateThumbnailWithTransform: true as NSNumber
            ]
            if let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) {
                let uiImage = UIImage(cgImage: cgImage)
                DispatchQueue.main.async {
                    self.thumbnail = uiImage
                }
            }
        }
    }
}
