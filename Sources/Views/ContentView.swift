import AVFoundation
import SwiftUI

struct ContentView: View {
    @StateObject private var camera = CameraManager()

    @State private var showTonePad = false
    @State private var showQuickTools = false
    @State private var showSettings = false
    @State private var showPoseSheet = false
    @State private var activePose: PoseGuideItem?
    @State private var showApertureBar = false
    @State private var showRecipes = false
    @State private var showLogPicker = false
    @State private var showLUTStrip = true
    @State private var showLastPhotoSheet = false
    @State private var shutterFlash = false
    @State private var pinchStartDisplayZoom: Double?
    @State private var evDragStartBias: Double?
    @State private var showEVHud = false

    private var anyModalSheetOpen: Bool {
        showPoseSheet || showSettings || showRecipes || showLogPicker || showLastPhotoSheet
    }

    private func dismissFloatingPanels() {
        withAnimation(.easeOut(duration: 0.16)) {
            showQuickTools = false
            showTonePad = false
            showApertureBar = false
        }
    }

    private let goldTint = Color(hex: "#FFD60A")
    private let cyanTint = Color(hex: "#32ADE6")

    var body: some View {
        GeometryReader { rootGeo in
            let screenW = rootGeo.size.width

            ZStack {
                // Official iOS 17.2+ Physical Volume Button Shutter (zero false triggers on mode switch!)
                HardwareShutterCaptureView(isEnabled: camera.volumeShutterEnabled) {
                    camera.triggerCapture()
                }
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)

                // Deep Obsidian + Ambient Liquid Glass Refraction Backdrop
                ZStack {
                    Color(hex: "#06070A")
                    RadialGradient(
                        colors: [
                            camera.selectedLUT.accentColor.opacity(0.18),
                            Color.clear
                        ],
                        center: .bottom,
                        startRadius: 20,
                        endRadius: 340
                    )
                    RadialGradient(
                        colors: [
                            (camera.logProfile != .off ? cyanTint : goldTint).opacity(0.10),
                            Color.clear
                        ],
                        center: .topTrailing,
                        startRadius: 10,
                        endRadius: 260
                    )
                }
                .ignoresSafeArea()

                if camera.permissionDenied {
                    permissionPlaceholder
                } else {
                    VStack(spacing: 0) {
                        topGlassDock
                            .frame(width: screenW)
                            .padding(.top, 4)
                            .padding(.bottom, 6)

                        viewfinderArea(screenW: screenW)

                        bottomGlassDeck(screenW: screenW)
                            .frame(width: screenW)
                            .padding(.top, 6)
                            .padding(.bottom, 6)
                    }
                    .frame(width: screenW, height: rootGeo.size.height)
                    .clipped()
                }

                // Floating Liquid Glass Toast Banner
                if let toast = camera.statusToast {
                    VStack {
                        Text(toast)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 8)
                            .liquidGlassPanel(cornerRadius: 999)
                            .padding(.top, 50)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .animation(.easeInOut(duration: 0.2), value: camera.statusToast)
                }
            }
            .buttonStyle(.plain)
        }
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: anyModalSheetOpen) { _, isOpen in
            camera.aiDirector.isPausedForModal = isOpen
        }
        .sheet(isPresented: $showSettings) {
            AppSettingsView(camera: camera)
        }
        .sheet(isPresented: $showRecipes) {
            RecipesSheetView(camera: camera, library: camera.lutLibrary)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showLogPicker) {
            LogProfileSheetView(camera: camera)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showPoseSheet) {
            AIPoseCoachSheetView(camera: camera, activePose: $activePose)
                .presentationDetents([.medium, .large])
        }
        .fullScreenCover(isPresented: $showLastPhotoSheet) {
            InAppGalleryView(camera: camera)
        }
    }

    // MARK: - Floating Liquid Glass Top Dock

    private var topGlassDock: some View {
        HStack(spacing: 5) {
            // Flash
            Button {
                cycleFlash()
            } label: {
                Image(systemName: flashIcon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(camera.flashMode == .off ? .white.opacity(0.8) : .black)
                    .frame(width: 28, height: 28)
                    .liquidGlass(active: camera.flashMode != .off, tint: goldTint)
            }

            if camera.captureMode == .video {
                // 4K / 1080p
                Button {
                    camera.cycleVideoResolution()
                } label: {
                    Text(camera.videoResolution.rawValue)
                        .font(.system(size: 9.5, weight: .black, design: .monospaced))
                        .foregroundStyle(camera.videoResolution == .uhd4K ? .black : .white)
                        .padding(.horizontal, 8)
                        .frame(height: 27)
                        .liquidGlass(active: camera.videoResolution == .uhd4K, tint: goldTint)
                }

                // 24 / 30 / 60 fps
                Button {
                    camera.cycleVideoFPS()
                } label: {
                    Text("\(camera.videoFPS.rawValue)")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(camera.videoFPS == .fps60 ? .black : .white.opacity(0.92))
                        .padding(.horizontal, 8)
                        .frame(height: 27)
                        .liquidGlass(active: camera.videoFPS == .fps60, tint: goldTint)
                }
            } else {
                // Capture Quality (HEIF / 48MP / RAW+)
                Button {
                    cycleQuality()
                } label: {
                    Text(camera.captureQuality.rawValue)
                        .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                        .foregroundStyle(camera.captureQuality == .heif12 ? .white.opacity(0.88) : .black)
                        .padding(.horizontal, 7.5)
                        .frame(height: 27)
                        .liquidGlass(active: camera.captureQuality != .heif12, tint: goldTint)
                }

                // Aspect Ratio
                Button {
                    cycleAspectRatio()
                } label: {
                    Text(camera.aspectRatio.rawValue)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 7.5)
                        .frame(height: 27)
                        .liquidGlass()
                }

                // Leica / Polaroid EXIF Frame
                Button {
                    cycleFrameStyle()
                } label: {
                    HStack(spacing: 2.5) {
                        Image(systemName: "photo.artframe")
                            .font(.system(size: 10.5, weight: .semibold))
                        if camera.frameStyle != .none {
                            Text(shortFrameLabel)
                                .font(.system(size: 8.5, weight: .bold))
                        }
                    }
                    .foregroundStyle(camera.frameStyle == .none ? .white.opacity(0.82) : .black)
                    .padding(.horizontal, 7.5)
                    .frame(height: 27)
                    .liquidGlass(active: camera.frameStyle != .none, tint: goldTint)
                }
            }

            // 8 Cinema LOG Profiles Picker
            Button {
                guard !camera.isRecordingVideo else { return }
                showLogPicker = true
            } label: {
                Text(camera.logProfile.shortBadge)
                    .font(.system(size: 9.5, weight: .black, design: .monospaced))
                    .foregroundStyle(camera.logProfile == .off ? .white.opacity(0.85) : .black)
                    .padding(.horizontal, 8)
                    .frame(height: 27)
                    .liquidGlass(active: camera.logProfile != .off, tint: cyanTint)
            }

            Spacer(minLength: 2)

            // Grid
            Button {
                cycleGrid()
            } label: {
                Image(systemName: "grid")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(camera.gridStyle == .off ? .white.opacity(0.62) : .black)
                    .frame(width: 27, height: 27)
                    .liquidGlass(active: camera.gridStyle != .off, tint: goldTint)
            }

            // Quick Tools (Timer, 90s Date Stamp, 4K OIS, Torch, Volume Shutter, Mirror, Settings)
            let toolsBadgeActive = showQuickTools || camera.timerMode != .off || camera.filmDateStampEnabled || camera.isTorchOn
            Button {
                withAnimation(.easeOut(duration: 0.16)) {
                    showQuickTools.toggle()
                    if showQuickTools {
                        showTonePad = false
                        showApertureBar = false
                    }
                }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(toolsBadgeActive ? .black : .white.opacity(0.88))
                    .frame(width: 27, height: 27)
                    .liquidGlass(active: toolsBadgeActive, tint: goldTint)
            }

            // Recipes
            Button {
                showRecipes = true
            } label: {
                Image(systemName: "bookmark.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(goldTint)
                    .frame(width: 27, height: 27)
                    .liquidGlass()
            }

            // AUTO <-> PRO Liquid Glass Pill
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    camera.isProMode.toggle()
                    camera.syncRenderState()
                }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Text(camera.isProMode ? "PRO" : "AUTO")
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundStyle(camera.isProMode ? .black : .white)
                    .padding(.horizontal, 9.5)
                    .frame(height: 27)
                    .liquidGlass(active: camera.isProMode, tint: goldTint)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .liquidGlassPanel(cornerRadius: 999)
        .padding(.horizontal, 8)
    }

    // MARK: - Edge-to-Edge Optical Glass Viewfinder + Floating Liquid Glass HUD

    private func viewfinderArea(screenW: CGFloat) -> some View {
        GeometryReader { geo in
            let frameSize = fittedViewfinderSize(
                maxW: screenW - 10,
                maxH: geo.size.height,
                aspect: camera.aspectRatio.portraitAspect
            )

            ZStack {
                MetalPreviewView(camera: camera)
                    .frame(width: frameSize.width, height: frameSize.height)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.38),
                                        Color.white.opacity(0.06),
                                        Color.white.opacity(0.18)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.0
                            )
                    }
                    .shadow(color: .black.opacity(0.55), radius: 18, x: 0, y: 8)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        // Tap outside on viewfinder immediately dismisses any open floating panel!
                        if showQuickTools || showTonePad || showApertureBar {
                            dismissFloatingPanels()
                            return
                        }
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
                                let base = pinchStartDisplayZoom ?? camera.displayZoom
                                if pinchStartDisplayZoom == nil {
                                    pinchStartDisplayZoom = base
                                }
                                camera.pinchZoom(scale: value, baseDisplayZoom: base)
                            }
                            .onEnded { _ in
                                pinchStartDisplayZoom = nil
                            }
                    )
                    // Vertical 1-finger drag on viewfinder adjusts Exposure (EV) like native iPhone Camera!
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 16)
                            .onChanged { value in
                                // Only activate on predominantly vertical swipes
                                guard abs(value.translation.height) > abs(value.translation.width) * 1.4 else { return }
                                if evDragStartBias == nil {
                                    evDragStartBias = camera.evBias
                                    withAnimation(.easeInOut(duration: 0.14)) { showEVHud = true }
                                }
                                let start = evDragStartBias ?? 0.0
                                let deltaEV = Double(-value.translation.height / 110.0)
                                camera.setEVBias(start + deltaEV)
                            }
                            .onEnded { _ in
                                evDragStartBias = nil
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
                                    if evDragStartBias == nil {
                                        withAnimation(.easeOut(duration: 0.2)) { showEVHud = false }
                                    }
                                }
                            }
                    )

                // Composition Grid
                if camera.gridStyle != .off {
                    CompositionGridOverlay(style: camera.gridStyle)
                        .frame(width: frameSize.width, height: frameSize.height)
                        .allowsHitTesting(false)
                }

                // AI Pose Coach Translucent Ghost Silhouette Guide
                if let activePose {
                    PoseSilhouetteOverlay(pose: activePose)
                        .frame(width: frameSize.width, height: frameSize.height)
                        .allowsHitTesting(false)
                }

                // Live AI Face Tracking Corner Brackets (isolated subview so ContentView never re-renders!)
                AIFaceTrackingOverlay(aiDirector: camera.aiDirector, frameSize: frameSize)
                    .frame(width: frameSize.width, height: frameSize.height)
                    .allowsHitTesting(false)

                // Horizon Level (Pro Mode — isolated telemetry observer)
                if camera.isProMode {
                    HorizonLevelOverlay(telemetry: camera.proTelemetry)
                        .allowsHitTesting(false)
                }

                // Focus Reticle
                if let pt = camera.focusIndicatorPoint {
                    let rx = (1.0 - pt.y) * frameSize.width
                    let ry = pt.x * frameSize.height
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(camera.isAEAFSecured ? Color.orange : goldTint, lineWidth: 1.6)
                        .frame(width: 64, height: 64)
                        .shadow(color: goldTint.opacity(0.35), radius: 6)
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

                // Floating Sun Exposure (EV) Swipe Indicator
                if showEVHud || abs(camera.evBias) >= 0.1 {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            HStack(spacing: 4) {
                                Image(systemName: "sun.max.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(goldTint)
                                Text(String(format: "%+.1f EV", camera.evBias))
                                    .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .liquidGlassPanel(cornerRadius: 999)
                            .padding(.trailing, 10)
                        }
                        Spacer()
                    }
                    .frame(width: frameSize.width, height: frameSize.height)
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }

                // Live 90s Glowing Film Date Stamp Preview (Bottom-Right Corner)
                if camera.filmDateStampEnabled && camera.captureMode != .video {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Text(liveFilmDateText)
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color(red: 1.0, green: 0.62, blue: 0.14))
                                .shadow(color: Color(red: 1.0, green: 0.32, blue: 0.02).opacity(0.9), radius: 4)
                                .padding(.trailing, 14)
                                .padding(.bottom, 54)
                        }
                    }
                    .frame(width: frameSize.width, height: frameSize.height)
                    .allowsHitTesting(false)
                }

                // Top Viewfinder HUD Badges (Cinema LOG / Portrait Bokeh / 4K FPS / REC)
                VStack(spacing: 6) {
                    HStack {
                        if camera.logProfile != .off {
                            HStack(spacing: 4) {
                                Text(camera.logProfile.rawValue.uppercased())
                                    .font(.system(size: 9, weight: .black, design: .monospaced))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3.5)
                                    .liquidGlass(active: true, tint: cyanTint)
                                if camera.logViewLUTEnabled {
                                    Text("VIEW LUT")
                                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(goldTint)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3.5)
                                        .liquidGlass()
                                }
                            }
                        }
                        Spacer()
                        if camera.captureMode == .portrait {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(camera.portraitSubjectDetected ? Color.black : goldTint)
                                    .frame(width: 5.5, height: 5.5)
                                Text(
                                    camera.portraitHardwareDepthActive
                                        ? "LiDAR DEPTH • \(camera.portraitLensStyle.rawValue.uppercased())"
                                        : (camera.portraitSubjectDetected
                                            ? "XÓA PHÔNG • \(camera.portraitLensStyle.rawValue.uppercased())"
                                            : "CHÂN DUNG • CHẠM CHỦ THỂ")
                                )
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .foregroundStyle(camera.portraitSubjectDetected ? .black : goldTint)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .liquidGlass(active: camera.portraitSubjectDetected, tint: goldTint)
                        } else if camera.captureMode == .video {
                            Text("\(camera.videoResolution.rawValue) • \(camera.videoFPS.label)")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.95))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .liquidGlass()
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 10)

                    if camera.isRecordingVideo {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 7, height: 7)
                            Text("REC \(camera.formattedRecordingTime)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .liquidGlass(active: true, tint: .red)
                    } else if let pose = activePose {
                        // Active AI Pose Coach instruction banner with 1-tap dismiss
                        HStack(spacing: 6) {
                            Image(systemName: "figure.stand")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(goldTint)
                            Text("\(pose.title): \(pose.tip)")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                            Spacer(minLength: 4)
                            Button {
                                withAnimation(.easeOut(duration: 0.16)) { activePose = nil }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 15))
                                    .foregroundStyle(.white.opacity(0.75))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .liquidGlassPanel(cornerRadius: 14)
                        .padding(.horizontal, 10)
                    } else {
                        // Isolated Live AI Scene + Multi-LUT Advisor HUD (zero main-view re-render overhead!)
                        AIDirectorBannerView(
                            aiDirector: camera.aiDirector,
                            camera: camera
                        )
                        .padding(.horizontal, 10)
                    }
                    Spacer()
                }
                .frame(width: frameSize.width, height: frameSize.height)

                // Shutter Flash
                if shutterFlash {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color.white.opacity(0.68))
                        .frame(width: frameSize.width, height: frameSize.height)
                        .allowsHitTesting(false)
                }

                // Bottom Viewfinder Floating Glass Overlays (Tone Pad + Portrait Aperture + Focal Lenses)
                VStack(spacing: 8) {
                    Spacer()

                    if showQuickTools {
                        QuickToolsPanelView(
                            camera: camera,
                            onOpenSettings: { showSettings = true },
                            onClose: {
                                withAnimation(.easeOut(duration: 0.16)) { showQuickTools = false }
                            }
                        )
                        .padding(.horizontal, 10)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    if showTonePad {
                        ToneColorPadView(
                            camera: camera,
                            onClose: {
                                withAnimation(.easeOut(duration: 0.16)) { showTonePad = false }
                            }
                        )
                        .padding(.horizontal, 10)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    // Portrait Bokeh Liquid Glass Controls (4 Lens Characters + Simulated f/1.2 - f/8.0)
                    if camera.captureMode == .portrait {
                        VStack(spacing: 6) {
                            if showApertureBar {
                                HStack(spacing: 8) {
                                    Text("f/1.2")
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(goldTint)
                                    Slider(
                                        value: $camera.portraitAperture,
                                        in: 1.2...8.0,
                                        step: 0.2
                                    )
                                    .tint(goldTint)
                                    Text("f/8.0")
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.75))
                                    Button {
                                        withAnimation(.easeOut(duration: 0.16)) { showApertureBar = false }
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 9, weight: .black))
                                            .foregroundStyle(.white.opacity(0.85))
                                            .frame(width: 20, height: 20)
                                            .background(Color.white.opacity(0.14))
                                            .clipShape(Circle())
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .liquidGlassPanel(cornerRadius: 999)
                                .padding(.horizontal, 14)
                                .transition(.opacity)
                            }

                            HStack(spacing: 8) {
                                Button {
                                    camera.cyclePortraitLensStyle()
                                    UISelectionFeedbackGenerator().selectionChanged()
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: "camera.aperture")
                                            .font(.system(size: 10.5, weight: .bold))
                                        Text(camera.portraitLensStyle.rawValue)
                                            .font(.system(size: 10.5, weight: .bold))
                                    }
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 11)
                                    .frame(height: 27)
                                    .liquidGlass()
                                }

                                Button {
                                    withAnimation(.easeOut(duration: 0.16)) {
                                        showApertureBar.toggle()
                                        if showApertureBar {
                                            showQuickTools = false
                                            showTonePad = false
                                        }
                                    }
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                } label: {
                                    Text(String(format: "ƒ %.1f", camera.portraitAperture))
                                        .font(.system(size: 11, weight: .black, design: .monospaced))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 11)
                                        .frame(height: 27)
                                        .liquidGlass(active: true, tint: goldTint)
                                }
                            }
                        }
                    }

                    // Hold-to-Compare Original vs LUT Pill + AI Pose Coach Quick Button
                    HStack(spacing: 8) {
                        if camera.selectedLUT.fileName != nil || camera.logProfile != .off {
                            Text(camera.isComparingOriginal ? "ẢNH GỐC" : "SO SÁNH")
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .foregroundStyle(camera.isComparingOriginal ? .black : .white.opacity(0.92))
                                .padding(.horizontal, 9)
                                .frame(height: 25)
                                .liquidGlass(active: camera.isComparingOriginal, tint: goldTint)
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { _ in
                                            if !camera.isComparingOriginal {
                                                camera.isComparingOriginal = true
                                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                            }
                                        }
                                        .onEnded { _ in
                                            camera.isComparingOriginal = false
                                        }
                                )
                        }

                        Spacer()

                        // AI Pose Coach Quick Toggle + Instant Off (X) when active
                        HStack(spacing: 5) {
                            if activePose != nil {
                                Button {
                                    withAnimation(.easeOut(duration: 0.16)) { activePose = nil }
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .black))
                                        .foregroundStyle(.white)
                                        .frame(width: 25, height: 25)
                                        .liquidGlass()
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                dismissFloatingPanels()
                                showPoseSheet = true
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: activePose != nil ? "figure.stand.line.dotted.figure.stand" : "figure.stand")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(activePose != nil ? "Đổi dáng" : "Gợi ý dáng")
                                        .font(.system(size: 9, weight: .black, design: .rounded))
                                }
                                .foregroundStyle(activePose != nil ? .black : .white.opacity(0.92))
                                .padding(.horizontal, 9)
                                .frame(height: 25)
                                .liquidGlass(active: activePose != nil, tint: goldTint)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 10)

                    // Centered Floating Liquid Glass Swipe-to-Zoom Ruler Wheel
                    if !camera.isUsingFrontCamera {
                        ZoomDialControlView(camera: camera)
                            .padding(.bottom, 10)
                    }
                }
                .frame(width: frameSize.width, height: frameSize.height)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: screenW)
    }

    // MARK: - Liquid Glass Bottom Control Deck

    private func bottomGlassDeck(screenW: CGFloat) -> some View {
        VStack(spacing: 8) {
            if camera.isProMode {
                ProDialControlView(camera: camera)
                    .padding(.horizontal, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if showLUTStrip {
                LUTStripView(camera: camera, library: camera.lutLibrary)
                    .frame(width: screenW)
            }

            // Liquid Glass Mode Switcher Pill (PHOTO • CHÂN DUNG • VIDEO)
            HStack(spacing: 4) {
                ForEach(CaptureMode.allCases) { mode in
                    let isSelected = camera.captureMode == mode
                    Button {
                        guard !camera.isRecordingVideo else { return }
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                            camera.setCaptureMode(mode)
                        }
                        UISelectionFeedbackGenerator().selectionChanged()
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .tracking(0.6)
                            .foregroundStyle(isSelected ? .black : .white.opacity(0.75))
                            .padding(.horizontal, 12)
                            .frame(height: 26)
                            .background {
                                if isSelected {
                                    Capsule().fill(goldTint)
                                }
                            }
                    }
                }
            }
            .padding(3)
            .liquidGlassPanel(cornerRadius: 999)

            // Symmetrical Liquid Glass Shutter Bar
            HStack(spacing: 0) {
                // Left: Photo Gallery Button (opens full-screen swipeable Gallery!) + Tone Pad
                HStack(spacing: 11) {
                    Button {
                        showLastPhotoSheet = true
                    } label: {
                        if let thumb = camera.lastCapturedThumbnail {
                            Image(uiImage: thumb)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 44, height: 44)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(Color.white.opacity(0.45), lineWidth: 1.1)
                                )
                                .shadow(color: .black.opacity(0.4), radius: 6, y: 3)
                        } else {
                            Image(systemName: "photo.on.rectangle")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.white.opacity(0.7))
                                .frame(width: 44, height: 44)
                                .liquidGlass(cornerRadius: 12)
                        }
                    }

                    let toneActive = showTonePad || !camera.toneStyle.isNeutral || !camera.filmLook.isNeutral
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            showTonePad.toggle()
                            if showTonePad {
                                showQuickTools = false
                                showApertureBar = false
                            }
                        }
                    } label: {
                        Image(systemName: "slider.horizontal.below.square.and.square.filled")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(toneActive ? .black : .white.opacity(0.9))
                            .frame(width: 40, height: 40)
                            .liquidGlass(active: toneActive, tint: goldTint)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Center: Crystal Liquid Glass & Titanium Shutter Button
                Button {
                    if camera.captureMode != .video {
                        withAnimation(.easeOut(duration: 0.08)) { shutterFlash = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            withAnimation(.easeIn(duration: 0.12)) { shutterFlash = false }
                        }
                    }
                    camera.triggerCapture()
                } label: {
                    ZStack {
                        // Native iOS 26/27 Interactive Liquid Glass Shutter Ring
                        Circle()
                            .fill(Color.clear)
                            .frame(width: 74, height: 74)
                            .liquidGlass(active: false, cornerRadius: 37)
                            .overlay(
                                Circle().strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(0.92),
                                            Color.white.opacity(0.32),
                                            Color.white.opacity(0.70)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 2.6
                                )
                            )
                            .shadow(color: .black.opacity(0.45), radius: 10, y: 4)

                        if camera.captureMode == .video {
                            RoundedRectangle(cornerRadius: camera.isRecordingVideo ? 8 : 29, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: "#FF453A"), Color(hex: "#D70015")],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(
                                    width: camera.isRecordingVideo ? 28 : 58,
                                    height: camera.isRecordingVideo ? 28 : 58
                                )
                                .shadow(color: .red.opacity(0.45), radius: 8)
                                .animation(.spring(response: 0.25, dampingFraction: 0.8), value: camera.isRecordingVideo)
                        } else {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: camera.isCapturing
                                            ? [goldTint, Color(hex: "#E6B800")]
                                            : [Color.white, Color(hex: "#E5E5EA")],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 58, height: 58)
                                .scaleEffect(camera.isCapturing ? 0.88 : 1.0)
                                .animation(.easeInOut(duration: 0.12), value: camera.isCapturing)
                        }
                    }
                }

                // Right: LUT Drawer Glass Toggle + Flip Camera Glass Button
                HStack(spacing: 11) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showLUTStrip.toggle()
                        }
                    } label: {
                        Image(systemName: "camera.filters")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(showLUTStrip ? .black : .white.opacity(0.85))
                            .frame(width: 40, height: 40)
                            .liquidGlass(active: showLUTStrip, tint: goldTint)
                    }

                    Button {
                        camera.flipCamera()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .liquidGlass()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: - Helpers

    private var shortFrameLabel: String {
        switch camera.frameStyle {
        case .none: return ""
        case .leicaWhite: return "LW"
        case .leicaDark: return "LB"
        case .polaroid: return "POL"
        case .film35mm: return "35mm"
        }
    }

    private var liveFilmDateText: String {
        let df = DateFormatter()
        df.dateFormat = "''yy  MM  dd"
        return df.string(from: Date())
    }

    private var permissionPlaceholder: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill")
                .font(.system(size: 48))
                .foregroundStyle(goldTint)
            Text("Cần quyền truy cập Camera")
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text("Hãy vào Cài đặt -> NDLPro Cam và bật quyền Camera + Ảnh để chụp chân dung xóa phông & quay 4K Log.")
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
            .tint(goldTint)
            .foregroundStyle(.black)
        }
    }

    private func fittedViewfinderSize(maxW: CGFloat, maxH: CGFloat, aspect: CGFloat) -> CGSize {
        let safeW = max(100, maxW)
        let safeH = max(100, maxH)
        let targetH = safeW / aspect
        if targetH <= safeH {
            return CGSize(width: safeW, height: targetH)
        } else {
            return CGSize(width: safeH * aspect, height: safeH)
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
            .stroke(Color.white.opacity(0.26), lineWidth: 0.7)
        }
    }
}

struct HorizonLevelOverlay: View {
    @ObservedObject var telemetry: ProTelemetry

    private var isLevel: Bool { abs(telemetry.rollAngleDegrees) < 1.2 }

    var body: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(isLevel ? Color(hex: "#FFD60A") : Color.white.opacity(0.65))
                .frame(width: 28, height: 1.5)
            Circle()
                .fill(isLevel ? Color(hex: "#FFD60A") : Color.white.opacity(0.65))
                .frame(width: 4, height: 4)
            Rectangle()
                .fill(isLevel ? Color(hex: "#FFD60A") : Color.white.opacity(0.65))
                .frame(width: 28, height: 1.5)
        }
        .rotationEffect(.degrees(-telemetry.rollAngleDegrees))
        .animation(.linear(duration: 0.06), value: telemetry.rollAngleDegrees)
    }
}
