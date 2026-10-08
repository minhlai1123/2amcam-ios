//
//  VignetteFilter.swift
//  TwoAMCam
//
//  Bộ lọc Vignette quang học: Tối nhẹ 4 góc để gom ánh sáng flash vào trung tâm.
//  Thích ứng tự động với mọi tỷ lệ khung hình (Aspect Ratio) mà không làm viền đen bị cứng.
//

import Foundation
import CoreImage

public final class VignetteFilter {
    public init() {}

    /// Áp dụng hiệu ứng Vignette tự nhiên dựa trên kích thước thực tế của ảnh
    public func applyVignette(to image: CIImage, configuration: FilmConfiguration) -> CIImage {
        guard let vignetteFilter = CIFilter(name: "CIVignette") else {
            return image
        }

        vignetteFilter.setValue(image, forKey: kCIInputImageKey)
        // Cường độ vignette nhẹ nhàng
        vignetteFilter.setValue(configuration.vignetteIntensity, forKey: kCIInputIntensityKey)
        // Bán kính bao phủ theo tỷ lệ ảnh
        vignetteFilter.setValue(configuration.vignetteRadius, forKey: kCIInputRadiusKey)

        return vignetteFilter.outputImage ?? image
    }
}
