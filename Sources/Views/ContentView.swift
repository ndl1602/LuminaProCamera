import AVFoundation
import SwiftUI

struct ContentView: View {
    @StateObject private var camera = CameraManager()

    @State private var showTonePad = false
    @State private var showRecipes = false
    @State private var showLUTStrip = true
    @State private var showLastPhotoSheet = false
    @State private var shutterFlash = false
    @State private var pinchStartZoom: CGFloat = 1.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if camera.permissionDenied {
                permissionPlaceholder
            } else {
                VStack(spacing: 0) {
                    topControlBar
                        .padding(.horizontal, 14)
                        .padding(.top, 6)
                        .padding(.bottom, 8)

                    viewfinderArea

                    bottomDeck
                        .padding(.top, 8)
                        .padding(.bottom, 10)
                }
            }

            // Toast notification banner
            if let toast = camera.statusToast {
                VStack {
                    Text(toast)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial)
                        .background(Color.black.opacity(0.6))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
                        .padding(.top, 56)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(.easeInOut(duration: 0.2), value: camera.statusToast)
            }
        }
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
        .sheet(isPresented: $showRecipes) {
            RecipesSheetView(camera: camera, library: camera.lutLibrary)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showLastPhotoSheet) {
            if let img = camera.lastCapturedThumbnail {
                ZStack(alignment: .topTrailing) {
                    Color.black.ignoresSafeArea()
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Button {
                        showLastPhotoSheet = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(20)
                    }
                }
            }
        }
    }

    // MARK: - Top Control Bar

    private var topControlBar: some View {
        HStack(spacing: 10) {
            // Flash
            Button {
                cycleFlash()
            } label: {
                Image(systemName: flashIcon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(camera.flashMode == .off ? .white.opacity(0.75) : .yellow)
                    .frame(width: 32, height: 32)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Circle())
            }

            // Capture Quality (HEIF / 48MP / RAW+)
            Button {
                cycleQuality()
            } label: {
                Text(camera.captureQuality.rawValue)
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .foregroundStyle(camera.captureQuality == .heif12 ? .white : .yellow)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(camera.captureQuality == .heif12 ? Color.clear : Color.yellow.opacity(0.5), lineWidth: 1)
                    )
            }

            // Aspect Ratio
            Button {
                cycleAspectRatio()
            } label: {
                Text(camera.aspectRatio.rawValue)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Capsule())
            }

            // Leica / Polaroid EXIF Frame Toggle
            if camera.captureMode == .photo {
                Button {
                    cycleFrameStyle()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "photo.artframe")
                            .font(.system(size: 11))
                        if camera.frameStyle != .none {
                            Text(camera.frameStyle.rawValue)
                                .font(.system(size: 9, weight: .bold))
                        }
                    }
                    .foregroundStyle(camera.frameStyle == .none ? .white.opacity(0.75) : .black)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(camera.frameStyle == .none ? Color.white.opacity(0.1) : Color.yellow)
                    .clipShape(Capsule())
                }
            }

            // Timer
            Button {
                cycleTimer()
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "timer")
                        .font(.system(size: 11))
                    if camera.timerMode != .off {
                        Text(camera.timerMode.label)
                            .font(.system(size: 10, weight: .bold))
                    }
                }
                .foregroundStyle(camera.timerMode == .off ? .white.opacity(0.75) : .yellow)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.1))
                .clipShape(Capsule())
            }

            Spacer()

            // Recipes shortcut
            Button {
                showRecipes = true
            } label: {
                Image(systemName: "bookmark.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.yellow)
                    .frame(width: 32, height: 32)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Circle())
            }

            // Hybrid Mode Switch: INSTANT <-> PRO
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    camera.isProMode.toggle()
                    camera.syncRenderState()
                }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Text(camera.isProMode ? "PRO" : "AUTO")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(camera.isProMode ? .black : .white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(camera.isProMode ? Color.yellow : Color.white.opacity(0.16))
                    .clipShape(Capsule())
            }
        }
    }

    // MARK: - Live Metal Viewfinder + Overlays

    private var viewfinderArea: some View {
        GeometryReader { geo in
            let frameSize = fittedViewfinderSize(in: geo.size, aspect: camera.aspectRatio.portraitAspect)

            ZStack {
                MetalPreviewView(camera: camera)
                    .frame(width: frameSize.width, height: frameSize.height)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        let nx = max(0, min(1, location.x / max(frameSize.width, 1)))
                        let ny = max(0, min(1, location.y / max(frameSize.height, 1)))
                        camera.focusAt(normalizedPoint: CGPoint(x: ny, y: 1.0 - nx), lockAEAF: false)
                    }
                    .onLongPressGesture(minimumDuration: 0.45) {
                        camera.focusAt(normalizedPoint: CGPoint(x: 0.5, y: 0.5), lockAEAF: true)
                        camera.showToast("Đã khóa nét & sáng (AE/AF Lock)")
                    }
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                camera.pinchZoom(scale: value, baseZoom: pinchStartZoom)
                            }
                            .onEnded { _ in
                                pinchStartZoom = camera.currentZoomFactor
                            }
                    )

                // Composition Grid
                if camera.gridStyle != .off {
                    CompositionGridOverlay(style: camera.gridStyle)
                        .frame(width: frameSize.width, height: frameSize.height)
                        .allowsHitTesting(false)
                }

                // Horizon Level (Pro Mode)
                if camera.isProMode {
                    HorizonLevelOverlay(rollDegrees: camera.rollAngleDegrees)
                        .allowsHitTesting(false)
                }

                // Focus Reticle
                if let pt = camera.focusIndicatorPoint {
                    let rx = (1.0 - pt.y) * frameSize.width
                    let ry = pt.x * frameSize.height
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(camera.isAEAFSecured ? Color.orange : Color.yellow, lineWidth: 1.6)
                        .frame(width: 68, height: 68)
                        .position(
                            x: (geo.size.width - frameSize.width) / 2 + rx,
                            y: (geo.size.height - frameSize.height) / 2 + ry
                        )
                        .allowsHitTesting(false)
                }

                // Countdown Overlay
                if camera.countdownRemaining > 0 {
                    Text("\(camera.countdownRemaining)")
                        .font(.system(size: 84, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.6), radius: 12)
                }

                // Live Video Recording Pill
                if camera.isRecordingVideo {
                    VStack {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 8, height: 8)
                            Text("REC \(camera.formattedRecordingTime)")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Color.red.opacity(0.85))
                        .clipShape(Capsule())
                        .padding(.top, 12)
                        Spacer()
                    }
                }

                // Shutter Flash
                if shutterFlash {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white.opacity(0.75))
                        .frame(width: frameSize.width, height: frameSize.height)
                        .allowsHitTesting(false)
                }

                // Floating Tone & Color Pad Popover
                if showTonePad {
                    VStack {
                        Spacer()
                        ToneColorPadView(camera: camera)
                            .padding(.horizontal, 14)
                            .padding(.bottom, 12)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Bottom Control Deck

    private var bottomDeck: some View {
        VStack(spacing: 10) {
            // Focal Length Selector (13 / 24 / 28 / 35 / 48 / 77mm) + Quick Tools
            HStack(spacing: 6) {
                if !camera.isUsingFrontCamera {
                    HStack(spacing: 4) {
                        ForEach(FocalLengthOption.allCases) { lens in
                            Button {
                                camera.setFocalLength(lens)
                                UISelectionFeedbackGenerator().selectionChanged()
                            } label: {
                                Text(lens.rawValue)
                                    .font(.system(size: 11, weight: camera.focalLength == lens ? .black : .semibold, design: .rounded))
                                    .foregroundStyle(camera.focalLength == lens ? .black : .white.opacity(0.8))
                                    .frame(width: 34, height: 26)
                                    .background(camera.focalLength == lens ? Color.yellow : Color.white.opacity(0.1))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }

                Spacer()

                // Tone & Color Pad Toggle (iPhone 16/17/18 Pro Max style)
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        showTonePad.toggle()
                    }
                } label: {
                    Image(systemName: "slider.horizontal.below.square.and.square.filled")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(showTonePad || !camera.toneStyle.isNeutral || !camera.filmLook.isNeutral ? .black : .white)
                        .frame(width: 34, height: 28)
                        .background(showTonePad || !camera.toneStyle.isNeutral || !camera.filmLook.isNeutral ? Color.yellow : Color.white.opacity(0.12))
                        .clipShape(Capsule())
                }

                // Grid Toggle
                Button {
                    cycleGrid()
                } label: {
                    Image(systemName: "grid")
                        .font(.system(size: 13))
                        .foregroundStyle(camera.gridStyle == .off ? .white.opacity(0.55) : .yellow)
                        .frame(width: 30, height: 28)
                        .background(Color.white.opacity(0.1))
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)

            // Pro Manual Dial (Only visible when PRO mode is toggled ON)
            if camera.isProMode {
                ProDialControlView(camera: camera)
                    .padding(.horizontal, 12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Instant LUT Film Strip
            if showLUTStrip {
                LUTStripView(camera: camera, library: camera.lutLibrary)
            }

            // PHOTO / VIDEO Mode Switcher
            HStack(spacing: 20) {
                ForEach(CaptureMode.allCases) { mode in
                    Button {
                        guard !camera.isRecordingVideo else { return }
                        withAnimation(.easeInOut(duration: 0.18)) {
                            camera.captureMode = mode
                        }
                        UISelectionFeedbackGenerator().selectionChanged()
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .tracking(1.0)
                            .foregroundStyle(camera.captureMode == mode ? .yellow : .white.opacity(0.5))
                    }
                }
            }
            .padding(.top, 2)

            // Main Shutter Bar
            HStack {
                // Last Photo Thumbnail
                Button {
                    if camera.lastCapturedThumbnail != nil {
                        showLastPhotoSheet = true
                    }
                } label: {
                    if let thumb = camera.lastCapturedThumbnail {
                        Image(uiImage: thumb)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.white.opacity(0.35), lineWidth: 1.5)
                            )
                    } else {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(0.12))
                            .frame(width: 48, height: 48)
                            .overlay(Image(systemName: "photo").foregroundStyle(.white.opacity(0.5)))
                    }
                }
                .frame(width: 72, alignment: .leading)

                Spacer()

                // Tactile Shutter / Video Record Button
                Button {
                    if camera.captureMode == .photo {
                        withAnimation(.easeOut(duration: 0.08)) { shutterFlash = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            withAnimation(.easeIn(duration: 0.12)) { shutterFlash = false }
                        }
                    }
                    camera.triggerCapture()
                } label: {
                    ZStack {
                        Circle()
                            .stroke(Color.white, lineWidth: 3.5)
                            .frame(width: 74, height: 74)
                        if camera.captureMode == .video {
                            RoundedRectangle(cornerRadius: camera.isRecordingVideo ? 8 : 31, style: .continuous)
                                .fill(Color.red)
                                .frame(
                                    width: camera.isRecordingVideo ? 30 : 62,
                                    height: camera.isRecordingVideo ? 30 : 62
                                )
                                .animation(.spring(response: 0.25, dampingFraction: 0.8), value: camera.isRecordingVideo)
                        } else {
                            Circle()
                                .fill(camera.isCapturing ? Color.yellow : Color.white)
                                .frame(width: 62, height: 62)
                                .scaleEffect(camera.isCapturing ? 0.88 : 1.0)
                                .animation(.easeInOut(duration: 0.12), value: camera.isCapturing)
                        }
                    }
                }

                Spacer()

                // Right Controls: LUT Drawer Toggle + Flip Camera
                HStack(spacing: 10) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showLUTStrip.toggle()
                        }
                    } label: {
                        Image(systemName: "camera.filters")
                            .font(.system(size: 16))
                            .foregroundStyle(showLUTStrip ? .yellow : .white.opacity(0.7))
                            .frame(width: 36, height: 36)
                            .background(Color.white.opacity(0.1))
                            .clipShape(Circle())
                    }

                    Button {
                        camera.flipCamera()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(Color.white.opacity(0.12))
                            .clipShape(Circle())
                    }
                }
                .frame(width: 90, alignment: .trailing)
            }
            .padding(.horizontal, 18)
            .padding(.top, 2)
        }
    }

    // MARK: - Helpers

    private var permissionPlaceholder: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill")
                .font(.system(size: 48))
                .foregroundStyle(.yellow)
            Text("Cần quyền truy cập Camera")
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text("Hãy vào Cài đặt -> LuminaPro và bật quyền Camera + Ảnh để chụp ảnh với LUT 3D.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button("Mở Cài đặt") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.yellow)
            .foregroundStyle(.black)
        }
    }

    private func fittedViewfinderSize(in available: CGSize, aspect: CGFloat) -> CGSize {
        let maxW = available.width - 12
        let maxH = available.height
        let targetH = maxW / aspect
        if targetH <= maxH {
            return CGSize(width: maxW, height: targetH)
        } else {
            return CGSize(width: maxH * aspect, height: maxH)
        }
    }

    private var flashIcon: String {
        switch camera.flashMode {
        case .auto: return "bolt.badge.a.fill"
        case .on: return "bolt.fill"
        default: return "bolt.slash.fill"
        }
    }

    private func cycleFlash() {
        switch camera.flashMode {
        case .off: camera.flashMode = .auto
        case .auto: camera.flashMode = .on
        default: camera.flashMode = .off
        }
    }

    private func cycleQuality() {
        switch camera.captureQuality {
        case .heif12:
            camera.captureQuality = .heif48
            camera.showToast("Chế độ 48MP HEIF + LUT")
        case .heif48:
            if camera.isProRAWSupported {
                camera.captureQuality = .proRAW
                camera.showToast("Chế độ Apple ProRAW + Ảnh LUT")
            } else {
                camera.captureQuality = .heif12
                camera.showToast("Chế độ 12MP HEIF nhanh")
            }
        case .proRAW:
            camera.captureQuality = .heif12
            camera.showToast("Chế độ 12MP HEIF nhanh")
        }
    }

    private func cycleAspectRatio() {
        let all = AspectRatioOption.allCases
        if let idx = all.firstIndex(of: camera.aspectRatio) {
            camera.aspectRatio = all[(idx + 1) % all.count]
        }
    }

    private func cycleTimer() {
        let all = TimerMode.allCases
        if let idx = all.firstIndex(of: camera.timerMode) {
            camera.timerMode = all[(idx + 1) % all.count]
        }
    }

    private func cycleGrid() {
        let all = GridStyle.allCases
        if let idx = all.firstIndex(of: camera.gridStyle) {
            camera.gridStyle = all[(idx + 1) % all.count]
        }
    }

    private func cycleFrameStyle() {
        let all = FrameStyle.allCases
        if let idx = all.firstIndex(of: camera.frameStyle) {
            camera.frameStyle = all[(idx + 1) % all.count]
            camera.showToast("Khung ảnh: \(camera.frameStyle.rawValue)")
        }
    }
}

// MARK: - Composition Grid & Horizon Level Overlays

struct CompositionGridOverlay: View {
    let style: GridStyle

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let ratios: [CGFloat] = style == .thirds ? [1.0 / 3.0, 2.0 / 3.0] : [0.382, 0.618]

            Path { path in
                for r in ratios {
                    path.move(to: CGPoint(x: w * r, y: 0))
                    path.addLine(to: CGPoint(x: w * r, y: h))
                    path.move(to: CGPoint(x: 0, y: h * r))
                    path.addLine(to: CGPoint(x: w, y: h * r))
                }
            }
            .stroke(Color.white.opacity(0.28), lineWidth: 0.75)
        }
    }
}

struct HorizonLevelOverlay: View {
    let rollDegrees: Double

    private var isLevel: Bool { abs(rollDegrees) < 1.2 }

    var body: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(isLevel ? Color.yellow : Color.white.opacity(0.65))
                .frame(width: 28, height: 1.5)
            Circle()
                .fill(isLevel ? Color.yellow : Color.white.opacity(0.65))
                .frame(width: 4, height: 4)
            Rectangle()
                .fill(isLevel ? Color.yellow : Color.white.opacity(0.65))
                .frame(width: 28, height: 1.5)
        }
        .rotationEffect(.degrees(-rollDegrees))
        .animation(.linear(duration: 0.06), value: rollDegrees)
    }
}
