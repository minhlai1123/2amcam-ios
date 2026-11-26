//
//  FilmPipeline.swift
//  TwoAMCam
//
//  Điều phối toàn bộ quy trình xử lý đồ họa Offline Film Look trên iOS.
//  Thực hiện trên dedicated background queue, tái sử dụng CIContext/Metal,
//  bảo đảm an toàn bộ nhớ (memory-safe) và fallback an toàn nếu phát sinh lỗi.
//

import Foundation
import CoreImage
import ImageIO

public struct ProcessedFilmOutput {
    public let processedData: Data
    public let executionTimeMs: Double
    public let width: Int
    public let height: Int
    public let isFallback: Bool

    public init(
        processedData: Data,
        executionTimeMs: Double,
        width: Int,
        height: Int,
        isFallback: Bool = false
    ) {
        self.processedData = processedData
        self.executionTimeMs = executionTimeMs
        self.width = width
        self.height = height
        self.isFallback = isFallback
    }
}

public final class FilmPipeline {
    public static let shared = FilmPipeline()

    public var configuration: FilmConfiguration
    private let colorFilter: ColorCubeFilter
    private let vignetteFilter: VignetteFilter
    private let grainFilter: FilmGrainFilter

    /// Queue riêng biệt tuần tự (Serial) xử lý ảnh nhằm kiểm soát concurrency, tránh OOM khi spam shutter
    private let processingQueue = DispatchQueue(label: "com.twoamcam.filmpipeline.queue", qos: .userInitiated)

    public init(
        configuration: FilmConfiguration = .default,
        colorFilter: ColorCubeFilter = ColorCubeFilter(),
        vignetteFilter: VignetteFilter = VignetteFilter(),
        grainFilter: FilmGrainFilter = FilmGrainFilter()
    ) {
        self.configuration = configuration
        self.colorFilter = colorFilter
        self.vignetteFilter = vignetteFilter
        self.grainFilter = grainFilter
    }

    /// Xử lý ảnh JPEG thô thành ảnh JPEG chất film 2AM Flash hoàn chỉnh
    /// - Parameters:
    ///   - rawJpegData: Dữ liệu JPEG thu được từ AVCapturePhotoOutput
    ///   - completion: Callback trả về kết quả ProcessedFilmOutput trên Main Queue
    public func process(
        rawJpegData: Data,
        completion: @escaping (ProcessedFilmOutput) -> Void
    ) {
        processingQueue.async { [weak self] in
            guard let self = self else {
                DispatchQueue.main.async {
                    completion(ProcessedFilmOutput(processedData: rawJpegData, executionTimeMs: 0, width: 0, height: 0, isFallback: true))
                }
                return
            }

            let startTime = CFAbsoluteTimeGetCurrent()

            // 1. Kiểm tra tính hợp lệ và Decode CIImage (giữ orientation EXIF)
            guard let sourceImage = CIImage(data: rawJpegData, options: [.applyOrientationProperty: true]) else {
                let durationMs = (CFAbsoluteTimeGetCurrent() - startTime) * 1000.0
                DispatchQueue.main.async {
                    completion(ProcessedFilmOutput(
                        processedData: rawJpegData,
                        executionTimeMs: durationMs,
                        width: 0,
                        height: 0,
                        isFallback: true
                    ))
                }
                return
            }

            let extent = sourceImage.extent
            let width = Int(extent.width)
            let height = Int(extent.height)

            // 2. Tone & Film Color Transformation (Crushed blacks, flash pop, warm/green tint)
            let colorGradedImage = self.colorFilter.applyFilmLook(to: sourceImage, configuration: self.configuration)

            // 3. Optical Vignette (Tối nhẹ 4 góc gom sáng vào chủ thể)
            let vignettedImage = self.vignetteFilter.applyVignette(to: colorGradedImage, configuration: self.configuration)

            // 4. Organic Film Grain (Hạt noise mịn ngẫu nhiên theo seed)
            let seed = UInt32.random(in: 1...1_000_000)
            let grainedImage = self.grainFilter.applyFilmGrain(
                to: vignettedImage,
                intensity: self.configuration.grainIntensity,
                randomSeed: seed
            )

            // 5. Render và Encode JPEG qua Metal CIContext dùng chung
            let ciContext = MetalContextHolder.shared.ciContext
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

            guard let finalJpegData = ciContext.jpegRepresentation(
                of: grainedImage,
                colorSpace: colorSpace,
                options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyFactor as String): self.configuration.jpegQuality]
            ) else {
                // Fallback an toàn về ảnh gốc nếu render thất bại
                let durationMs = (CFAbsoluteTimeGetCurrent() - startTime) * 1000.0
                DispatchQueue.main.async {
                    completion(ProcessedFilmOutput(
                        processedData: rawJpegData,
                        executionTimeMs: durationMs,
                        width: width,
                        height: height,
                        isFallback: true
                    ))
                }
                return
            }

            let durationMs = (CFAbsoluteTimeGetCurrent() - startTime) * 1000.0

            DispatchQueue.main.async {
                completion(ProcessedFilmOutput(
                    processedData: finalJpegData,
                    executionTimeMs: durationMs,
                    width: width,
                    height: height,
                    isFallback: false
                ))
            }
        }
    }
}
