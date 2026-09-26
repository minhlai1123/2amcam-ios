import Foundation

/// The two fixed shooting modes. Each locks the lens at a preset focus
/// position instead of relying on slow, flicker-prone continuous AF in the dark.
enum CameraMode: String, CaseIterable, Identifiable {
    case portrait = "Portrait"
    case group = "Group"

    var id: String { rawValue }

    /// AVCaptureDevice.setFocusModeLocked(lensPosition:) takes a normalized
    /// 0...1 value, not meters directly. 0 = focused at infinity, 1 = closest
    /// focus distance the lens supports. These were picked empirically to land
    /// near the 0.8-1.2m (portrait) / 2-3m (group) targets on a typical iPhone
    /// wide lens — tune per-device if you calibrate against real hardware.
    var lensPosition: Float {
        switch self {
        case .portrait: return 0.62   // ~0.8-1.2m
        case .group:    return 0.34   // ~2-3m
        }
    }

    var approxDistanceLabel: String {
        switch self {
        case .portrait: return "0.8–1.2m"
        case .group:    return "2–3m"
        }
    }
}
