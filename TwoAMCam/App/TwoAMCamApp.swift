//
//  TwoAMCamApp.swift
//  TwoAMCam
//
//  Entry point của ứng dụng 2AM Cam trên iOS.
//

import SwiftUI

@main
struct TwoAMCamApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            CameraView()
        }
    }
}
