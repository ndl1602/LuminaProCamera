import SwiftUI

/// Compact Floating Liquid Glass Quick-Tools Panel for v3.0 Flagship controls:
/// Timer (Off / 3s / 10s), 90s Film Date Stamp, 4K Cinematic Stabilization,
/// Continuous Torch, Hardware Volume Shutter, and Front Selfie Mirror.
struct QuickToolsPanelView: View {
    @ObservedObject var camera: CameraManager

    private let goldTint = Color(hex: "#FFD60A")

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("CÔNG CỤ NHANH")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                Button {
                    camera.aiDirector.isEnabled.toggle()
                    if !camera.aiDirector.isEnabled { camera.aiDirector.reset() }
                    camera.showToast(camera.aiDirector.isEnabled ? "Trợ lý AI gợi ý LUT & Bố cục: BẬT" : "Trợ lý AI: TẮT")
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 9.5, weight: .bold))
                        Text(camera.aiDirector.isEnabled ? "AI: BẬT" : "AI: Tắt")
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                    }
                    .foregroundStyle(camera.aiDirector.isEnabled ? .black : .white.opacity(0.75))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .liquidGlass(active: camera.aiDirector.isEnabled, tint: Color(hex: "#32ADE6"))
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                // 1. Timer (Off / 3s / 10s)
                toolTile(
                    icon: "timer",
                    title: "Hẹn giờ",
                    value: camera.timerMode.label,
                    active: camera.timerMode != .off,
                    tint: goldTint
                ) {
                    let all = TimerMode.allCases
                    if let idx = all.firstIndex(of: camera.timerMode) {
                        camera.timerMode = all[(idx + 1) % all.count]
                        camera.showToast("Hẹn giờ chụp: \(camera.timerMode.label)")
                    }
                }

                // 2. 90s Glowing Film Date Stamp
                toolTile(
                    icon: "calendar.badge.clock",
                    title: "Date 90s",
                    value: camera.filmDateStampEnabled ? "BẬT" : "Tắt",
                    active: camera.filmDateStampEnabled,
                    tint: .orange
                ) {
                    camera.filmDateStampEnabled.toggle()
                    camera.showToast(camera.filmDateStampEnabled ? "Dấu ngày phim 90s ('26): BẬT" : "Dấu ngày phim 90s: TẮT")
                }

                // 3. 4K Cinematic Stabilization (OIS)
                toolTile(
                    icon: "hand.raised.fingers.spread.fill",
                    title: "Chống rung",
                    value: camera.stabilizationEnabled ? "Cinema" : "Tắt",
                    active: camera.stabilizationEnabled,
                    tint: Color(hex: "#32ADE6")
                ) {
                    camera.toggleStabilization()
                }

                // 4. Continuous Torch (Video Flashlight)
                toolTile(
                    icon: camera.isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill",
                    title: "Đèn quay",
                    value: camera.isTorchOn ? "BẬT" : "Tắt",
                    active: camera.isTorchOn,
                    tint: goldTint
                ) {
                    camera.toggleTorch()
                }

                // 5. Physical Volume Button Shutter
                toolTile(
                    icon: "speaker.wave.2.fill",
                    title: "Nút Vol",
                    value: camera.volumeShutterEnabled ? "Chụp" : "Tắt",
                    active: camera.volumeShutterEnabled,
                    tint: .green
                ) {
                    camera.volumeShutterEnabled.toggle()
                    camera.showToast(camera.volumeShutterEnabled ? "Bấm nút Âm lượng để chụp: BẬT" : "Nút Âm lượng chụp: TẮT")
                }

                // 6. Front Camera Selfie Mirror
                toolTile(
                    icon: "arrow.left.and.right.righttriangle.left.righttriangle.right.fill",
                    title: "Lật Selfie",
                    value: camera.mirrorFrontCamera ? "Gương" : "Thật",
                    active: camera.mirrorFrontCamera,
                    tint: .purple
                ) {
                    camera.toggleMirrorFrontCamera()
                }
            }
        }
        .padding(12)
        .liquidGlassPanel(cornerRadius: 20)
        .buttonStyle(.plain)
    }

    private func toolTile(
        icon: String,
        title: String,
        value: String,
        active: Bool,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(active ? .black : .white.opacity(0.85))
                Text(title)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(active ? .black : .white)
                Text(value)
                    .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                    .foregroundStyle(active ? .black.opacity(0.72) : .white.opacity(0.55))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .liquidGlass(active: active, tint: tint, cornerRadius: 13)
        }
    }
}
