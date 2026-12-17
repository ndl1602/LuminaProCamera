import SwiftUI

/// Isolated live AI Director Multi-LUT HUD:
/// - Shows accurate detected scene (16 contexts) + quick `×` hide button
/// - Scrollable row of 4–5 spot-on 1-tap LUT recommendations tailored to the live scene!
struct AIDirectorBannerView: View {
    @ObservedObject var aiDirector: AIDirectorEngine
    @ObservedObject var camera: CameraManager

    private let goldTint = Color(hex: "#FFD60A")
    private let cyanTint = Color(hex: "#32ADE6")

    var body: some View {
        if aiDirector.isEnabled, let sug = aiDirector.suggestion {
            let matchingPresets: [LUTPreset] = sug.recommendedLUTIDs.compactMap { id in
                camera.lutLibrary.presets.first(where: { $0.id == id })
            }

            VStack(spacing: 5) {
                // Row 1: Detected Scene + Quick Disable (X)
                HStack(spacing: 5) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(cyanTint)
                    Text(sug.sceneName)
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            aiDirector.isEnabled = false
                            aiDirector.reset()
                        }
                        camera.savePreferences()
                        camera.showToast("Đã tắt gợi ý AI (bật lại trong •••)")
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 8.5, weight: .black))
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(width: 20, height: 20)
                            .fastGlassCard(active: false, tint: .white, cornerRadius: 999)
                    }
                    .buttonStyle(.plain)
                }

                // Row 2: Scrollable 4-5 Spot-On AI LUT Chips (1-Tap Apply!)
                if !matchingPresets.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(matchingPresets) { preset in
                                let active = (camera.selectedLUT.id == preset.id)
                                Button {
                                    camera.selectedLUT = preset
                                    UISelectionFeedbackGenerator().selectionChanged()
                                    camera.showToast("AI đã áp màu: \(preset.name)")
                                } label: {
                                    HStack(spacing: 3.5) {
                                        Circle()
                                            .fill(preset.accentColor)
                                            .frame(width: 5, height: 5)
                                        Text(active ? "✓ \(preset.name)" : preset.name)
                                            .font(.system(size: 9, weight: .bold, design: .rounded))
                                            .lineLimit(1)
                                    }
                                    .foregroundStyle(active ? .black : .white.opacity(0.92))
                                    .padding(.horizontal, 8)
                                    .frame(height: 22)
                                    .fastGlassCard(active: active, tint: goldTint, cornerRadius: 999)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .liquidGlassPanel(cornerRadius: 15)
            .transition(.opacity)
        }
    }
}

/// Delicate golden corner brackets tracking detected face in Portrait / AI mode.
struct AIFaceTrackingOverlay: View {
    @ObservedObject var aiDirector: AIDirectorEngine
    let frameSize: CGSize

    var body: some View {
        if aiDirector.isEnabled, let box = aiDirector.trackedFaceRect {
            let w = box.width * frameSize.width
            let h = box.height * frameSize.height
            let cx = box.midX * frameSize.width
            let cy = (1.0 - box.midY) * frameSize.height

            FaceCornerBrackets()
                .stroke(Color(hex: "#FFD60A").opacity(0.82), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                .frame(width: max(42, w * 1.15), height: max(42, h * 1.15))
                .position(x: cx, y: cy)
                .animation(.easeOut(duration: 0.16), value: box)
        }
    }
}

private struct FaceCornerBrackets: Shape {
    func path(in rect: CGRect) -> Path {
        let len = min(rect.width, rect.height) * 0.24
        var p = Path()

        p.move(to: CGPoint(x: rect.minX, y: rect.minY + len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.minY))

        p.move(to: CGPoint(x: rect.maxX - len, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + len))

        p.move(to: CGPoint(x: rect.minX, y: rect.maxY - len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.maxY))

        p.move(to: CGPoint(x: rect.maxX - len, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - len))

        return p
    }
}
