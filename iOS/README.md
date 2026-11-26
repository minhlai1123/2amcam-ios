# TwoAMCam — iOS (SwiftUI + AVFoundation)

## Setup
1. Open Xcode → New Project → App → SwiftUI, name it `TwoAMCam`, then replace
   the generated files with everything in this `TwoAMCam/` folder (drag the
   `Models`, `Camera`, `Processing`, `Storage`, `Views`, and `Resources`
   groups into the project, "Copy items if needed" checked).
2. Add to **Info.plist**:
   ```xml
   <key>NSCameraUsageDescription</key>
   <string>2AM Cam needs the camera to take flash photos.</string>
   ```
3. Make sure `Resources/LUT.png` is added to the app target (Target
   Membership checked) — it's read at runtime via `Bundle.main`.
4. Build on a **physical device** — the simulator has no camera/flash.

## What's implemented
- `Camera/CameraController.swift` — AVCaptureSession setup, flash forced on
  every capture, focus **locked** (not continuous AF) via
  `setFocusModeLocked(lensPosition:)`, driven by the active `CameraMode`.
- `Models/CameraMode.swift` — Portrait (~0.8–1.2m) / Group (~2–3m) presets.
  `lensPosition` is a normalized 0...1 value (Apple's API, not meters) —
  the two constants were picked to land in those ranges on a typical wide
  lens; recalibrate against your target device if you want exact distances.
- `Processing/ImageProcessor.swift` — Core Image pipeline: `CIColorCube`
  loaded from `Resources/LUT.png` (a 512×512 Hald-CLUT), `CIVignette`, and a
  soft-light-blended noise layer for grain. All GPU-backed via `CIContext`.
- `Storage/PhotoStore.swift` — saves JPEGs into the app's own
  `Documents/DailyRolls/yyyy-MM-dd/` folders (independent of the system
  Photos library, matching the "Daily Rolls" concept).
- `Views/CameraView.swift` — minimal viewfinder UI: mode pill, shutter,
  last-shot thumbnail, and a quick white flash-frame for shutter feedback.
- `Views/DailyRollView.swift` — grid gallery grouped by day.

## Regenerating the LUT
See `../assets/generate_lut.py` at the repo root — it builds the Hald-CLUT
programmatically (contrast + crushed blacks + warm highlight / cool shadow
split + saturation). Tweak the curve there and re-run to change the look;
copy the output into both `iOS/TwoAMCam/Resources/LUT.png` and
`Android/app/src/main/assets/LUT.png`.

## Not included (next steps)
- Real device calibration table for `lensPosition` (varies per iPhone model).
- Front-camera / mirror handling.
- Onboarding, settings, sharing/export flow.
- Unit tests for the LUT-loading math.
