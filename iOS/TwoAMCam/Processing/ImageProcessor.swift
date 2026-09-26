import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// Applies the "disposable flash at 2am" grade: a 64^3 color LUT baked from
/// Resources/LUT.png, a dark corner vignette to pull the eye to center, and
/// a light film-grain overlay. Runs on the GPU via Core Image, comfortably
/// under 300ms on-device for a single still.
final class ImageProcessor {
    static let shared = ImageProcessor()

    private let context = CIContext(options: [.useSoftwareRenderer: false])
    private let cubeData: Data
    private let cubeDimension: Int = 64

    private init() {
        cubeData = ImageProcessor.loadCubeData(dimension: 64)
    }

    func process(_ image: UIImage, completion: @escaping (UIImage) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let ciImage = CIImage(image: image) else {
                completion(image)
                return
            }

            let balanced = self.applyNightWhiteBalance(to: ciImage)
            let graded = self.applyLUT(to: balanced)
            let vignetted = self.applyVignette(to: graded)
            let grained = self.applyGrain(to: vignetted)

            guard
                let cgImage = self.context.createCGImage(grained, from: grained.extent)
            else {
                completion(image)
                return
            }
            let result = UIImage(cgImage: cgImage, scale: image.scale, orientation: image.imageOrientation)
            
            // Áp dụng Watermark
            let watermarked = self.applyWatermark(to: result)
            completion(watermarked)
        }
    }

    // MARK: - Watermark
    
    private func applyWatermark(to image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(at: .zero)
            
            let formatter = DateFormatter()
            formatter.dateFormat = "yy MM dd" // e.g. 98 10 24
            let dateString = " " + formatter.string(from: Date()) + " "
            
            let fontSize = image.size.height * 0.035
            let font = UIFont(name: "Courier-Bold", size: fontSize) ?? UIFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .bold)
            
            let shadow = NSShadow()
            shadow.shadowColor = UIColor.black.withAlphaComponent(0.8)
            shadow.shadowOffset = CGSize(width: 3, height: 3)
            shadow.shadowBlurRadius = 4
            
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor(red: 1.0, green: 0.6, blue: 0.2, alpha: 0.9),
                .shadow: shadow
            ]
            
            let textSize = dateString.size(withAttributes: attrs)
            let margin = fontSize
            let textRect = CGRect(
                x: image.size.width - textSize.width - margin,
                y: image.size.height - textSize.height - margin,
                width: textSize.width,
                height: textSize.height
            )
            
            dateString.draw(in: textRect, withAttributes: attrs)
        }
    }

    // MARK: - Night White Balance
    
    private func applyNightWhiteBalance(to image: CIImage) -> CIImage {
        // Cân bằng trắng đêm: Giảm bớt các tông màu vàng/đỏ gắt thường thấy
        // từ đèn sợi đốt trong bar/club.
        // Chuyển Temperature từ ấm (ví dụ 6500K) sang trung tính (khoảng 5500K).
        let filter = CIFilter.temperatureAndTint()
        filter.inputImage = image
        // Giả sử ánh sáng môi trường gốc bị ám vàng/đỏ (warm) ~ 6500K
        filter.neutral = CIVector(x: 6500, y: 0)
        // Kéo về nhiệt độ lạnh hơn một chút để cân bằng
        filter.targetNeutral = CIVector(x: 5500, y: 0)
        
        return filter.outputImage ?? image
    }

    // MARK: - LUT

    private func applyLUT(to image: CIImage) -> CIImage {
        let filter = CIFilter.colorCube()
        filter.inputImage = image
        filter.cubeDimension = Float(cubeDimension)
        filter.cubeData = cubeData
        return filter.outputImage ?? image
    }

    /// Reads Resources/LUT.png (a 512x512 Hald-CLUT: 8x8 grid of 64x64 tiles,
    /// tile index = blue level, x/y within tile = red/green level) and
    /// converts it into the flat RGBA float cube data CIColorCube expects.
    private static func loadCubeData(dimension: Int) -> Data {
        guard
            let url = Bundle.main.url(forResource: "LUT", withExtension: "png"),
            let ciImage = CIImage(contentsOf: url)
        else {
            return identityCubeData(dimension: dimension)
        }

        let context = CIContext()
        let width = Int(ciImage.extent.width)
        let height = Int(ciImage.extent.height)
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else {
            return identityCubeData(dimension: dimension)
        }

        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return identityCubeData(dimension: dimension)
        }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        let tilesPerRow = 8 // sqrt(dimension) for a 64-level cube
        var cube = [Float](repeating: 0, count: dimension * dimension * dimension * 4)

        for b in 0..<dimension {
            let tileRow = b / tilesPerRow
            let tileCol = b % tilesPerRow
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let px = tileCol * dimension + r
                    let py = tileRow * dimension + g
                    let pixelIndex = (py * width + px) * 4
                    guard pixelIndex + 2 < pixels.count else { continue }

                    let outIndex = (b * dimension * dimension + g * dimension + r) * 4
                    cube[outIndex + 0] = Float(pixels[pixelIndex + 0]) / 255.0 // R
                    cube[outIndex + 1] = Float(pixels[pixelIndex + 1]) / 255.0 // G
                    cube[outIndex + 2] = Float(pixels[pixelIndex + 2]) / 255.0 // B
                    cube[outIndex + 3] = 1.0
                }
            }
        }
        return Data(bytes: cube, count: cube.count * MemoryLayout<Float>.size)
    }

    /// Fallback: a no-op cube so the app still renders something if LUT.png
    /// is missing from the bundle.
    private static func identityCubeData(dimension: Int) -> Data {
        var cube = [Float](repeating: 0, count: dimension * dimension * dimension * 4)
        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let i = (b * dimension * dimension + g * dimension + r) * 4
                    cube[i + 0] = Float(r) / Float(dimension - 1)
                    cube[i + 1] = Float(g) / Float(dimension - 1)
                    cube[i + 2] = Float(b) / Float(dimension - 1)
                    cube[i + 3] = 1.0
                }
            }
        }
        return Data(bytes: cube, count: cube.count * MemoryLayout<Float>.size)
    }

    // MARK: - Vignette

    private func applyVignette(to image: CIImage) -> CIImage {
        let filter = CIFilter.vignette()
        filter.inputImage = image
        filter.intensity = 1.1
        filter.radius = 1.6
        return filter.outputImage ?? image
    }

    // MARK: - Grain

    private func applyGrain(to image: CIImage) -> CIImage {
        let noise = CIFilter.randomGenerator().outputImage!
            .cropped(to: image.extent)

        // Desaturate the noise and knock its opacity down before blending —
        // raw CIRandomGenerator output is far too strong on its own.
        let mono = CIFilter.colorControls()
        mono.inputImage = noise
        mono.saturation = 0
        mono.contrast = 1
        let monoNoise = mono.outputImage ?? noise

        let fade = CIFilter.colorMatrix()
        fade.inputImage = monoNoise
        fade.aVector = CIVector(x: 0, y: 0, z: 0, w: 0.06) // grain opacity
        let faded = fade.outputImage ?? monoNoise

        let blend = CIFilter.softLightBlendMode()
        blend.inputImage = faded
        blend.backgroundImage = image
        return blend.outputImage ?? image
    }
}
