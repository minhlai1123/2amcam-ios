//
//  LocalPhoto.swift
//  TwoAMCam
//
//  Model đại diện cho một bức ảnh film đã được xử lý và lưu trữ cục bộ trong App Sandbox.
//

import Foundation

public struct LocalPhoto: Identifiable, Equatable {
    public let id: String
    public let fileName: String
    public let fileURL: URL
    public let createdAt: Date
    public let dateKey: String
    public let fileSize: Int64

    public init(
        id: String,
        fileName: String,
        fileURL: URL,
        createdAt: Date,
        dateKey: String,
        fileSize: Int64
    ) {
        self.id = id
        self.fileName = fileName
        self.fileURL = fileURL
        self.createdAt = createdAt
        self.dateKey = dateKey
        self.fileSize = fileSize
    }
}
