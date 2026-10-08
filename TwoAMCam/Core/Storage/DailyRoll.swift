//
//  DailyRoll.swift
//  TwoAMCam
//
//  Model đại diện cho cuộn phim theo ngày (Daily Roll) chứa danh sách các ảnh chụp trong ngày.
//

import Foundation

public struct DailyRoll: Identifiable, Equatable {
    public var id: String { dateKey }
    public let dateKey: String
    public let photos: [LocalPhoto]

    public var photoCount: Int {
        photos.count
    }

    public init(dateKey: String, photos: [LocalPhoto]) {
        self.dateKey = dateKey
        self.photos = photos
    }
}
