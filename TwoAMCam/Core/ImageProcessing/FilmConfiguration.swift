//
//  FilmConfiguration.swift
//  TwoAMCam
//
//  Tập hợp các thông số hiệu chỉnh (calibration constants) cho phong cách ảnh Disposable Flash-Film.
//  Thiết kế mở để có thể tinh chỉnh tone màu, độ tương phản, vignette và grain mà không ảnh hưởng tới engine.
//

import Foundation
import CoreGraphics

public struct FilmConfiguration {
    /// Độ tương phản (1.0 là gốc, 1.20 - 1.30 cho tương phản gắt phong cách flash đêm)
    public var contrast: Float
    /// Độ sáng tổng thể / Flash highlight boost
    public var brightness: Float
    /// Độ bão hòa màu (0.85 - 0.95 để màu film disposable hơi muted nhẹ nhưng da vẫn tươi)
    public var saturation: Float
    /// Tỷ lệ dìm vùng tối (crushed blacks)
    public var shadowCrush: Float
    /// Hệ số ấm / ngả xanh lá nhẹ đặc trưng của film giá rẻ chụp đêm
    public var warmTint: Float
    public var greenTint: Float
    /// Cường độ bo tối 4 góc (Vignette)
    public var vignetteIntensity: Float
    public var vignetteRadius: Float
    /// Cường độ hạt film (Grain noise)
    public var grainIntensity: Float
    /// Chất lượng nén JPEG đầu ra (0.0 - 1.0)
    public var jpegQuality: CGFloat

    public init(
        contrast: Float = 1.24,
        brightness: Float = 0.04,
        saturation: Float = 0.92,
        shadowCrush: Float = -0.08,
        warmTint: Float = 1.06,
        greenTint: Float = 1.03,
        vignetteIntensity: Float = 0.60,
        vignetteRadius: Float = 1.10,
        grainIntensity: Float = 0.07,
        jpegQuality: CGFloat = 0.92
    ) {
        self.contrast = contrast
        self.brightness = brightness
        self.saturation = saturation
        self.shadowCrush = shadowCrush
        self.warmTint = warmTint
        self.greenTint = greenTint
        self.vignetteIntensity = vignetteIntensity
        self.vignetteRadius = vignetteRadius
        self.grainIntensity = grainIntensity
        self.jpegQuality = jpegQuality
    }

    public static let `default` = FilmConfiguration()
}
