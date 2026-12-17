import SwiftUI

/// Isolated live AI Director HUD banner (subscribes only to `AIDirectorEngine` so 120Hz camera UI stays lag-free).
/// Displays live detected scene, composition tip, and 1-tap recommended LUT pills from the 148-LUT catalog!
struct AIDirectorBannerView: View {
    @ObservedObject var aiDirector: AIDirectorEngine
    @ObservedObject var camera: CameraManager
    var onOpenPoseCoach: () -> Void

    private let goldTint = Color(hex: "#FFD60A")
    private let cyanTint = Color(hex: "#32ADE6")

    var body: some View {
        if aiDirector.isEnabled, let sug = aiDirector.suggestion {
            VStack(spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(cyanTint)
                    Text(sug.sceneName)
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    // 1-Tap Recommended LUT Chip
                    if let topID = sug.recommendedLUTIDs.first,
                       let preset = camera.lutLibrary.presets.first(where: { $0.id == topID }) {
                        let alreadyActive = (camera.selectedLUT.id == preset.id)
                        Button {
                            camera.selectedLUT = preset
                            UISelectionFeedbackGenerator().selectionChanged()
                            camera.showToast("AI đã áp màu: \(preset.name)")
                        } label: {
                            HStack(spacing: 3.5) {
                                Circle()
                                    .fill(preset.accentColor)
                                    .frame(width: 5.5, height: 5.5)
                                Text(alreadyActive ? "✓ \(preset.name)" : "Áp \(preset.name)")
                                    .font(.system(size: 9, weight: .black, design: .rounded))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(alreadyActive ? .black : goldTint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .liquidGlass(active: alreadyActive, tint: goldTint)
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Live Framing Tip
                HStack(spacing: 4) {
                    Image(systemName: sug.sceneIcon)
                        .font(.system(size: 8.5))
                        .foregroundStyle(goldTint.opacity(0.9))
                    Text(sug.framingTip)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .liquidGlassPanel(cornerRadius: 14)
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
            // Convert Vision normalized coords (origin bottom-left) to SwiftUI (origin top-left)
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

        // Top-left
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.minY))

        // Top-right
        p.move(to: CGPoint(x: rect.maxX - len, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + len))

        // Bottom-left
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY - len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.maxY))

        // Bottom-right
        p.move(to: CGPoint(x: rect.maxX - len, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - len))

        return p
    }
}
