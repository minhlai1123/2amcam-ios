//
//  FilmGrainFilter.swift
//  TwoAMCam
//
//  Bộ lọc sinh hạt Film Grain (Noise) hữu cơ.
//  Sử dụng CIRandomGenerator kết hợp seed dịch chuyển ngẫu nhiên cho từng ảnh,
//  hạt mịn tự nhiên, không che lấp chi tiết da và không rò rỉ RAM.
//

import Foundation
import CoreImage

public final class FilmGrainFilter {
    public init() {}

    /// Áp dụng lớp hạt film hữu cơ lên ảnh
    public func applyFilmGrain(
        to image: CIImage,
        intensity: Float = 0.07,
        randomSeed: UInt32 = arc4random()
    ) -> CIImage {
        guard intensity > 0.001 else { return image }

        // 1. Sinh nhiễu ngẫu nhiên bằng CIRandomGenerator
        guard let randomGenerator = CIFilter(name: "CIRandomGenerator"),
              let noiseImage = randomGenerator.outputImage else {
            return image
        }

        // 2. Dịch chuyển tọa độ (random offset seed) để mỗi bức ảnh có hạt hoàn toàn khác nhau
        let offsetX = CGFloat(randomSeed % 10000)
        let offsetY = CGFloat((randomSeed / 10000) % 10000)
        let shiftedNoise = noiseImage.transformed(by: CGAffineTransform(translationX: offsetX, y: offsetY))

        // 3. Chuyển đổi nhiễu màu thành nhiễu đơn sắc (monochrome noise) nhẹ nhàng
        guard let colorMatrix = CIFilter(name: "CIColorMatrix") else { return image }
        colorMatrix.setValue(shiftedNoise, forKey: kCIInputImageKey)

        let intensityScale = CGFloat(intensity)
        let rVector = CIVector(x: intensityScale, y: 0, z: 0, w: 0)
        let gVector = CIVector(x: 0, y: intensityScale, z: 0, w: 0)
        let bVector = CIVector(x: 0, y: 0, z: intensityScale, w: 0)
        let aVector = CIVector(x: 0, y: 0, z: 0, w: intensityScale * 0.5)

        colorMatrix.setValue(rVector, forKey: "inputRVector")
        colorMatrix.setValue(gVector, forKey: "inputGVector")
        colorMatrix.setValue(bVector, forKey: "inputBVector")
        colorMatrix.setValue(aVector, forKey: "inputAVector")

        guard let monochromeNoise = colorMatrix.outputImage else { return image }

        // 4. Crop nhiễu theo đúng kích thước bounding box của ảnh gốc
        let croppedNoise = monochromeNoise.cropped(to: image.extent)

        // 5. Hòa trộn hạt bằng CISoftLightBlendMode để giữ nguyên chi tiết da và highlight
        guard let blendFilter = CIFilter(name: "CISoftLightBlendMode") else {
            return image
        }
        blendFilter.setValue(croppedNoise, forKey: kCIInputImageKey)
        blendFilter.setValue(image, forKey: kCIInputBackgroundImageKey)

        return blendFilter.outputImage ?? image
    }
}
