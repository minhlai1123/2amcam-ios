//
//  MetalContextHolder.swift
//  TwoAMCam
//
//  Lưu giữ và tái sử dụng CIContext kết hợp Metal Device để tối ưu hóa hiệu năng render
//  và ngăn ngừa rò rỉ bộ nhớ đồ họa khi xử lý nhiều ảnh liên tiếp.
//

import Foundation
import CoreImage
import Metal

public final class MetalContextHolder {
    public static let shared = MetalContextHolder()

    public let metalDevice: MTLDevice?
    public let ciContext: CIContext

    private init() {
        if let defaultDevice = MTLCreateSystemDefaultDevice() {
            self.metalDevice = defaultDevice
            // Khởi tạo CIContext tăng tốc phần cứng bằng Metal
            let options: [CIContextOption: Any] = [
                .useSoftwareRenderer: false,
                .cacheIntermediates: false,
                .priorityRequestLow: false
            ]
            self.ciContext = CIContext(mtlDevice: defaultDevice, options: options)
        } else {
            // Fallback an toàn nếu phần cứng không hỗ trợ Metal
            self.metalDevice = nil
            self.ciContext = CIContext(options: [
                .useSoftwareRenderer: false,
                .cacheIntermediates: false
            ])
        }
    }
}
