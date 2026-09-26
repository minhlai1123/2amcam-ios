import UIKit

/// Persists captured photos to the app's own Documents/DailyRolls/yyyy-MM-dd
/// folder (not the system Photos library, so the in-app "Daily Rolls" album
/// stays independent of the user's camera roll — matching 2AM CAM's model).
final class PhotoStore: ObservableObject {
    static let shared = PhotoStore()

    @Published private(set) var rollsByDay: [String: [URL]] = [:]

    private let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private var rootDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("DailyRolls", isDirectory: true)
    }

    private init() {
        try? FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
        reload()
    }

    func save(_ image: UIImage) {
        let dayKey = dayFormatter.string(from: Date())
        let dayFolder = rootDirectory.appendingPathComponent(dayKey, isDirectory: true)
        try? FileManager.default.createDirectory(at: dayFolder, withIntermediateDirectories: true)

        let filename = "\(Int(Date().timeIntervalSince1970 * 1000)).jpg"
        let fileURL = dayFolder.appendingPathComponent(filename)

        guard let data = image.jpegData(compressionQuality: 0.92) else { return }
        try? data.write(to: fileURL)
        reload()
    }

    /// Rescans disk. Simple and fine at the volume a personal camera roll
    /// produces; swap for incremental updates if it ever needs to scale.
    func reload() {
        let fm = FileManager.default
        guard let dayFolders = try? fm.contentsOfDirectory(at: rootDirectory, includingPropertiesForKeys: nil) else {
            rollsByDay = [:]
            return
        }
        var result: [String: [URL]] = [:]
        for dayFolder in dayFolders {
            let files = (try? fm.contentsOfDirectory(at: dayFolder, includingPropertiesForKeys: [.creationDateKey])) ?? []
            let sorted = files.sorted { lhs, rhs in
                let l = (try? lhs.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast
                let r = (try? rhs.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast
                return l > r
            }
            result[dayFolder.lastPathComponent] = sorted
        }
        rollsByDay = result
    }

    var sortedDayKeys: [String] {
        rollsByDay.keys.sorted(by: >)
    }
}
