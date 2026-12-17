import SwiftUI

/// Interactive 2D Tone & Color Pad inspired by iPhone 16/17/18 Pro Max Photographic Styles,
/// combined with Optical Film Look sliders (Grain, Halation Bloom, Vignette).
struct ToneColorPadView: View {
    @ObservedObject var camera: CameraManager
    var onClose: () -> Void
    @State private var selectedTab: Int = 0 // 0 = Tone Pad, 1 = Film Look

    var body: some View {
        VStack(spacing: 12) {
            // Header with Segmented Tabs & Reset
            HStack {
                HStack(spacing: 4) {
                    tabButton("Tone & Color", index: 0)
                    tabButton("Film Optics", index: 1)
                }
                .padding(3)
                .background(Color.white.opacity(0.08))
                .clipShape(Capsule())

                Spacer()

                Button {
                    if selectedTab == 0 {
                        camera.toneStyle.reset()
                    } else {
                        camera.filmLook = FilmLook()
                    }
                    camera.syncRenderState()
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Text("Reset")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.12))
                        .clipShape(Capsule())
                }

                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(.white.opacity(0.88))
                        .frame(width: 24, height: 24)
                        .background(Color.white.opacity(0.14))
                        .clipShape(Circle())
                }
            }

            if selectedTab == 0 {
                tonePadSection
            } else {
                filmOpticsSection
            }
        }
        .padding(14)
        .liquidGlassPanel(cornerRadius: 22)
        .buttonStyle(.plain)
    }

    private func tabButton(_ title: String, index: Int) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedTab = index
            }
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(selectedTab == index ? .black : .white.opacity(0.75))
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(selectedTab == index ? Color.white : Color.clear)
                .clipShape(Capsule())
        }
    }

    // MARK: - 2D Interactive Tone & Color Pad

    private var tonePadSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let puckX = CGFloat((camera.toneStyle.color + 1.0) / 2.0) * w
                    let puckY = CGFloat((1.0 - (camera.toneStyle.tone + 1.0) / 2.0)) * h

                    ZStack {
                        // Subtle Photographic Styles dot grid
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(hex: "#2C2E35"),
                                        Color(hex: "#191A1F")
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )

                        // Crosshair axes
                        Path { path in
                            path.move(to: CGPoint(x: w / 2, y: 8))
                            path.addLine(to: CGPoint(x: w / 2, y: h - 8))
                            path.move(to: CGPoint(x: 8, y: h / 2))
                            path.addLine(to: CGPoint(x: w - 8, y: h / 2))
                        }
                        .stroke(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

                        // Edge labels
                        VStack {
                            Text("BRIGHT")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.white.opacity(0.45))
                            Spacer()
                            Text("MOODY")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        .padding(.vertical, 5)

                        HStack {
                            Text("MUTE")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.white.opacity(0.45))
                            Spacer()
                            Text("RICH")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        .padding(.horizontal, 6)

                        // Glowing Draggable Puck
                        Circle()
                            .fill(Color.yellow)
                            .frame(width: 22, height: 22)
                            .shadow(color: .yellow.opacity(0.65), radius: 8)
                            .overlay(Circle().stroke(Color.white, lineWidth: 2))
                            .position(x: max(12, min(w - 12, puckX)), y: max(12, min(h - 12, puckY)))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.18), lineWidth: 1)
                    )
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let nx = max(0, min(1, value.location.x / max(w, 1)))
                                let ny = max(0, min(1, value.location.y / max(h, 1)))
                                camera.toneStyle.color = Double(nx * 2.0 - 1.0)
                                camera.toneStyle.tone = Double((1.0 - ny) * 2.0 - 1.0)
                                camera.syncRenderState()
                            }
                    )
                }
                .frame(height: 118)

                // Readout badges
                VStack(alignment: .leading, spacing: 8) {
                    metricBadge(label: "TONE", value: String(format: "%+.0f", camera.toneStyle.tone * 100))
                    metricBadge(label: "COLOR", value: String(format: "%+.0f", camera.toneStyle.color * 100))
                    metricBadge(label: "WARM", value: String(format: "%+.0f", camera.toneStyle.warmth * 100))
                }
                .frame(width: 68)
            }

            // Warmth quick slider
            HStack(spacing: 8) {
                Image(systemName: "snowflake")
                    .font(.system(size: 11))
                    .foregroundStyle(.cyan.opacity(0.8))
                Slider(
                    value: Binding(
                        get: { camera.toneStyle.warmth },
                        set: {
                            camera.toneStyle.warmth = $0
                            camera.syncRenderState()
                        }
                    ),
                    in: -1.0...1.0
                )
                .tint(.orange)
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
            }
        }
    }

    // MARK: - Optical Film Sliders (Grain, Bloom, Vignette)

    private var filmOpticsSection: some View {
        VStack(spacing: 10) {
            opticSlider(
                icon: "sparkles",
                title: "Film Grain",
                value: Binding(
                    get: { camera.filmLook.grain },
                    set: {
                        camera.filmLook.grain = $0
                        camera.syncRenderState()
                    }
                )
            )
            opticSlider(
                icon: "sun.haze.fill",
                title: "Halation / Bloom",
                value: Binding(
                    get: { camera.filmLook.bloom },
                    set: {
                        camera.filmLook.bloom = $0
                        camera.syncRenderState()
                    }
                )
            )
            opticSlider(
                icon: "circle.dashed",
                title: "Lens Vignette",
                value: Binding(
                    get: { camera.filmLook.vignette },
                    set: {
                        camera.filmLook.vignette = $0
                        camera.syncRenderState()
                    }
                )
            )
        }
    }

    private func opticSlider(icon: String, title: String, value: Binding<Double>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundStyle(.yellow)
                .frame(width: 18)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.88))
                .frame(width: 105, alignment: .leading)
            Slider(value: value, in: 0...1)
                .tint(.yellow)
            Text("\(Int(value.wrappedValue * 100))%")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: 36, alignment: .trailing)
        }
    }

    private func metricBadge(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.white.opacity(0.5))
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(.yellow)
        }
    }
}
