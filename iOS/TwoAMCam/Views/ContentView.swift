import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            CameraView()
                .tabItem { Label("Camera", systemImage: "camera.fill") }

            DailyRollView()
                .tabItem { Label("Daily Rolls", systemImage: "square.grid.3x3.fill") }
        }
        .tint(.white)
    }
}
