# 2AM Cam (iOS)

> Disposable direct-flash & zone-focus film camera experience for iPhone. Built natively with Swift, SwiftUI, AVFoundation, Metal, and Core Image.

## 🌟 Core Features

- **Direct Flash Engine:**
  - Mandatory hardware strobe flash (`.on`) via `AVCapturePhotoSettings`.
  - Zero shutter lag and synchronized exposure metering.
  - Safe fallback when flash hardware is unavailable or in low battery state.
- **Zone Focus Presets:**
  - **Portrait Mode:** Locked lens position at ~0.8m – 1.2m (`lensPosition = 0.65f`) via `setFocusModeLocked(lensPosition:)`.
  - **Group Mode:** Locked lens position at ~2.0m – 3.0m (`lensPosition = 0.38f`) for group depth-of-field.
  - Smooth fallback to `.continuousAutoFocus` when custom manual focus is unsupported.
- **Core Image & Metal Film Processing Pipeline:**
  - High-contrast, saturated warm & green disposable night-flash tone.
  - Crushed blacks and flash highlight preservation.
  - Optical radial vignette drawing light toward the subject.
  - Procedural film grain noise overlay via Metal shaders.
  - Ultra-fast execution (< 150ms per frame) on dedicated background queues.
- **Daily Rolls (Local Storage):**
  - Pure offline file system storage organized into `DailyRolls/yyyy-MM-dd/`.
  - Zero database, zero cloud, zero external dependencies.
  - Atomic writes (`.tmp` -> replace) preventing file corruption.
  - Integrated `PhotoLibraryExporter` for saving directly to iOS Photos (`Pictures/2AM Cam`).
- **Minimalist Dark UI:**
  - Clean edge-to-edge camera viewfinder with `AVCaptureVideoPreviewLayer`.
  - Tactile shutter button with haptic feedback (`UIImpactFeedbackGenerator`).
  - Screen flash feedback animation (150ms white flash).
  - Daily Rolls viewer with full-screen photo viewer and export/delete controls.

## 🛠 Tech Stack

- **Language:** Swift 5.9+
- **UI Framework:** SwiftUI
- **Camera Framework:** AVFoundation
- **Image Processing:** Core Image + Metal
- **Storage:** Foundation FileSystem + Photos framework (`PHPhotoLibrary`)
- **Minimum Target:** iOS 16.0+

## 🚀 Getting Started

### Prerequisites

- macOS Sonoma 14.0 or newer
- Xcode 15.0 or newer
- Real iPhone device running iOS 16.0+ (AVFoundation camera and flash require physical hardware)

### Open in Xcode

```bash
# Clone the repository
git clone https://github.com/minhlai1123/2amcam-ios.git
cd 2amcam-ios

# Open Package in Xcode
open Package.swift
```

Alternatively, open Xcode and select **File -> Open...** -> select the `2amcam-ios` folder.

## 📄 License

MIT License.
