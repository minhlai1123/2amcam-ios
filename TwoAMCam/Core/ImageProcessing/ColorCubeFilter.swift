//
//  ColorCubeFilter.swift
//  TwoAMCam
//
//  Bộ lọc chuyển đổi màu film flash: Xử lý màu sắc, cân bằng tương phản,
//  dìm vùng tối (crushed blacks), đẩy highlight da mặt và ngả ấm/xanh lá nhẹ.
//

import Foundation
import CoreImage

public final class ColorCubeFilter {
    public init() {}

    /// Áp dụng tone màu film flash và điều chỉnh tương phản/vùng tối
    public func applyFilmLook(to image: CIImage, configuration: FilmConfiguration) -> CIImage {
        var outputImage = image

        // 1. Điều chỉnh Color Controls (Contrast, Brightness, Saturation)
        if let colorControls = CIFilter(name: "CIColorControls") {
            colorControls.setValue(outputImage, forKey: kCIInputImageKey)
            colorControls.setValue(configuration.contrast, forKey: kCIInputContrastKey)
            colorControls.setValue(configuration.brightness, forKey: kCIInputBrightnessKey)
            colorControls.setValue(configuration.saturation, forKey: kCIInputSaturationKey)
            if let result = colorControls.outputImage {
                outputImage = result
            }
        }

        // 2. Ma trận màu tạo chất ngả ấm và xanh lá nhẹ đặc trưng của film disposable
        if let colorMatrix = CIFilter(name: "CIColorMatrix") {
            colorMatrix.setValue(outputImage, forKey: kCIInputImageKey)

            // Tinh chỉnh nhẹ các vector kênh màu:
            // R: Tăng nhẹ ánh đỏ/vàng cho da ấm
            let rVector = CIVector(x: CGFloat(configuration.warmTint), y: 0.0, z: 0.0, w: 0.0)
            // G: Tăng nhẹ ánh xanh lá film
            let gVector = CIVector(x: 0.0, y: CGFloat(configuration.greenTint), z: 0.0, w: 0.0)
            // B: Giữ vừa phải để không bị ám xanh dương quá nhiều
            let bVector = CIVector(x: 0.0, y: 0.0, z: CGFloat(2.0 - configuration.warmTint), w: 0.0)
            // Dìm nhẹ kênh shadow qua bias vector (crushed blacks)
            let biasVector = CIVector(
                x: CGFloat(configuration.shadowCrush),
                y: CGFloat(configuration.shadowCrush),
                z: CGFloat(configuration.shadowCrush),
                w: 0.0
            )

            colorMatrix.setValue(rVector, forKey: "inputRVector")
            colorMatrix.setValue(gVector, forKey: "inputGVector")
            colorMatrix.setValue(bVector, forKey: "inputBVector")
            colorMatrix.setValue(biasVector, forKey: "inputBiasVector")

            if let result = colorMatrix.outputImage {
                outputImage = result
            }
        }

        return outputImage
    }

    /// Hỗ trợ nạp 3D Color LUT Cube nếu có dữ liệu cube/texture
    public func applyColorCube(to image: CIImage, cubeData: Data, cubeDimension: Int) -> CIImage {
        guard let colorCube = CIFilter(name: "CIColorCube") else { return image }
        colorCube.setValue(image, forKey: kCIInputImageKey)
        colorCube.setValue(cubeDimension, forKey: "inputCubeDimension")
        colorCube.setValue(cubeData, forKey: "inputCubeData")
        return colorCube.outputImage ?? image
    }
}
