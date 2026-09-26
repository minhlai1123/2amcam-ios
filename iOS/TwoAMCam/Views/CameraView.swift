import SwiftUI

struct CameraView: View {
    @StateObject private var controller = CameraController()
    @State private var showFlash = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            CameraPreview(session: controller.session)
                .ignoresSafeArea()

            // Brief white flash-frame to sell the "flash just fired" feel.
            Color.white
                .opacity(showFlash ? 1 : 0)
                .ignoresSafeArea()
                .animation(.easeOut(duration: 0.18), value: showFlash)

            VStack {
                modeToggle
                    .padding(.top, 12)
                Spacer()
                shutterBar
                    .padding(.bottom, 28)
            }
        }
        .onAppear { controller.configure() }
        .onDisappear { controller.stop() }
    }

    private var modeToggle: some View {
        HStack(spacing: 0) {
            ForEach(CameraMode.allCases) { mode in
                Button {
                    withAnimation(.spring(response: 0.3)) { controller.mode = mode }
                } label: {
                    Text(mode.rawValue)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(controller.mode == mode ? .black : .white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(controller.mode == mode ? Color.white : Color.clear)
                        .clipShape(Capsule())
                }
            }
        }
        .padding(4)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private var shutterBar: some View {
        HStack {
            thumbnail
            Spacer()
            shutterButton
            Spacer()
            Color.clear.frame(width: 44, height: 44) // symmetry spacer
        }
        .padding(.horizontal, 32)
    }

    private var thumbnail: some View {
        Group {
            if let image = controller.lastCapturedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.white.opacity(0.08)
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.4), lineWidth: 1))
    }

    private var shutterButton: some View {
        Button {
            triggerFlashFeedback()
            controller.capturePhoto()
        } label: {
            ZStack {
                Circle().stroke(.white, lineWidth: 4).frame(width: 72, height: 72)
                Circle().fill(.white).frame(width: 60, height: 60)
            }
        }
    }

    private func triggerFlashFeedback() {
        showFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { showFlash = false }
    }
}
