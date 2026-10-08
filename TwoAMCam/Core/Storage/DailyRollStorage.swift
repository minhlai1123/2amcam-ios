//
//  DailyRollStorage.swift
//  TwoAMCam
//
//  Quản lý lưu trữ ảnh cục bộ theo ngày (Daily Rolls) thuần File System.
//  Không sử dụng database, hỗ trợ atomic write, deterministic sort và an toàn concurrency.
//

import Foundation

public enum StorageError: Error, LocalizedError {
    case directoryCreationFailed(Error)
    case writeFailed(Error)
    case fileNotFound
    case emptyData

    public var errorDescription: String? {
        switch self {
        case .directoryCreationFailed(let err):
            return "Không thể tạo thư mục lưu trữ: \(err.localizedDescription)"
        case .writeFailed(let err):
            return "Ghi file ảnh thất bại: \(err.localizedDescription)"
        case .fileNotFound:
            return "File ảnh không tồn tại"
        case .emptyData:
            return "Dữ liệu ảnh rỗng, hủy thao tác lưu"
        }
    }
}

public final class DailyRollStorage {
    public static let shared = DailyRollStorage()

    private let fileManager: FileManager
    private let baseDirectoryURL: URL
    private let storageQueue = DispatchQueue(label: "com.twoamcam.storage.serialQueue", qos: .userInitiated)

    // DateFormatters sử dụng local timezone của thiết bị
    private let dayDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale.current
        formatter.timeZone = TimeZone.current
        return formatter
    }()

    private let fileTimestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss_SSS"
        formatter.locale = Locale.current
        formatter.timeZone = TimeZone.current
        return formatter
    }()

    public init(
        fileManager: FileManager = .default,
        customBaseURL: URL? = nil
    ) {
        self.fileManager = fileManager
        if let customBaseURL = customBaseURL {
            self.baseDirectoryURL = customBaseURL
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
            self.baseDirectoryURL = appSupport.appendingPathComponent("DailyRolls", isDirectory: true)
        }

        // Đảm bảo thư mục gốc tồn tại
        try? fileManager.createDirectory(at: self.baseDirectoryURL, withIntermediateDirectories: true, attributes: nil)
    }

    /// Lưu ảnh JPEG đã qua xử lý vào Daily Roll tương ứng với ngày chụp
    /// - Parameters:
    ///   - jpegData: Dữ liệu JPEG thành phẩm từ FilmPipeline
    ///   - date: Thời điểm chụp (mặc định là thời điểm hiện tại)
    /// - Returns: LocalPhoto đại diện cho file đã lưu thành công
    public func savePhoto(jpegData: Data, date: Date = Date()) throws -> LocalPhoto {
        guard !jpegData.isEmpty else {
            throw StorageError.emptyData
        }

        return try storageQueue.sync {
            let dateKey = dayDateFormatter.string(from: date)
            let dayDirectory = baseDirectoryURL.appendingPathComponent(dateKey, isDirectory: true)

            // 1. Tạo thư mục ngày nếu chưa có
            do {
                try fileManager.createDirectory(at: dayDirectory, withIntermediateDirectories: true, attributes: nil)
            } catch {
                throw StorageError.directoryCreationFailed(error)
            }

            // 2. Tạo tên file duy nhất chống collision
            var baseFileName = "IMG_\(fileTimestampFormatter.string(from: date))"
            var targetURL = dayDirectory.appendingPathComponent("\(baseFileName).jpg")
            var counter = 1
            while fileManager.fileExists(atPath: targetURL.path) {
                targetURL = dayDirectory.appendingPathComponent("\(baseFileName)_\(counter).jpg")
                counter += 1
            }

            // 3. Atomic Write: Ghi vào file tạm .tmp rồi atomic move sang .jpg
            let tempURL = dayDirectory.appendingPathComponent(".\(UUID().uuidString).tmp")

            do {
                try jpegData.write(to: tempURL, options: .atomic)
                if fileManager.fileExists(atPath: targetURL.path) {
                    try fileManager.removeItem(at: targetURL)
                }
                try fileManager.moveItem(at: tempURL, to: targetURL)
            } catch {
                try? fileManager.removeItem(at: tempURL)
                throw StorageError.writeFailed(error)
            }

            let finalFileName = targetURL.lastPathComponent
            let fileSize = (try? fileManager.attributesOfItem(atPath: targetURL.path)[.size] as? Int64) ?? Int64(jpegData.count)

            return LocalPhoto(
                id: finalFileName,
                fileName: finalFileName,
                fileURL: targetURL,
                createdAt: date,
                dateKey: dateKey,
                fileSize: fileSize
            )
        }
    }

    /// Đọc toàn bộ danh sách Daily Rolls theo thứ tự ngày mới nhất trước
    public func getDailyRolls() -> [DailyRoll] {
        storageQueue.sync {
            guard let subdirectories = try? fileManager.contentsOfDirectory(
                at: baseDirectoryURL,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else {
                return []
            }

            var rolls: [DailyRoll] = []

            for dirURL in subdirectories {
                var isDir: ObjCBool = false
                if fileManager.fileExists(atPath: dirURL.path, isDirectory: &isDir), isDir.boolValue {
                    let dateKey = dirURL.lastPathComponent
                    let photos = getPhotosInternal(for: dateKey, directoryURL: dirURL)
                    if !photos.isEmpty {
                        rolls.append(DailyRoll(dateKey: dateKey, photos: photos))
                    }
                }
            }

            // Sắp xếp ngày mới nhất lên đầu (Descending)
            return rolls.sorted { $0.dateKey > $1.dateKey }
        }
    }

    /// Đọc danh sách ảnh trong một ngày cụ thể
    public func getPhotos(for dateKey: String) -> [LocalPhoto] {
        storageQueue.sync {
            let dayDirectory = baseDirectoryURL.appendingPathComponent(dateKey, isDirectory: true)
            return getPhotosInternal(for: dateKey, directoryURL: dayDirectory)
        }
    }

    private func getPhotosInternal(for dateKey: String, directoryURL: URL) -> [LocalPhoto] {
        guard let files = try? fileManager.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.creationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var photos: [LocalPhoto] = []

        for fileURL in files {
            // Chỉ nhận file ảnh .jpg hợp lệ, bỏ qua file rác hoặc .tmp
            guard fileURL.pathExtension.lowercased() == "jpg" else { continue }

            guard let resourceValues = try? fileURL.resourceValues(forKeys: [.creationDateKey, .fileSizeKey]),
                  let size = resourceValues.fileSize, size > 0 else {
                continue // Bỏ qua file 0 bytes hoặc corrupt
            }

            let creationDate = resourceValues.creationDate ?? Date()
            let fileName = fileURL.lastPathComponent

            photos.append(LocalPhoto(
                id: fileName,
                fileName: fileName,
                fileURL: fileURL,
                createdAt: creationDate,
                dateKey: dateKey,
                fileSize: Int64(size)
            ))
        }

        // Sắp xếp ảnh mới nhất trước trong ngày (Descending)
        return photos.sorted { $0.createdAt > $1.createdAt }
    }

    /// Xóa một ảnh khỏi Daily Roll và dọn dẹp thư mục ngày nếu không còn ảnh
    public func deletePhoto(_ photo: LocalPhoto) throws {
        try storageQueue.sync {
            if fileManager.fileExists(atPath: photo.fileURL.path) {
                try fileManager.removeItem(at: photo.fileURL)
            }

            // Kiểm tra và dọn dẹp thư mục ngày nếu đã rỗng
            let dayDirectory = photo.fileURL.deletingLastPathComponent()
            if let remaining = try? fileManager.contentsOfDirectory(atPath: dayDirectory.path), remaining.isEmpty {
                try? fileManager.removeItem(at: dayDirectory)
            }
        }
    }
}
