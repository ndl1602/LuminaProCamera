import SwiftUI

/// Compact Floating Quick-Tools Panel (ZERO nested `.glassEffect()` for instant 120Hz open/close!)
/// Includes explicit `×` Close button + dedicated Settings button (`Cài đặt`).
struct QuickToolsPanelView: View {
    @ObservedObject var camera: CameraManager
    var onOpenSettings: () -> Void
    var onClose: () -> Void

    private let goldTint = Color(hex: "#FFD60A")

    var body: some View {
        VStack(spacing: 10) {
            // Header with AI Toggle, Settings Shortcut & Explicit Close (X) Button
            HStack(spacing: 8) {
                Text("CÔNG CỤ")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))

                Spacer()

                Button {
                    camera.aiDirector.isEnabled.toggle()
                    if !camera.aiDirector.isEnabled { camera.aiDirector.reset() }
                    camera.savePreferences()
                    camera.showToast(camera.aiDirector.isEnabled ? "Trợ lý AI: BẬT" : "Trợ lý AI: TẮT")
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 9.5, weight: .bold))
                        Text(camera.aiDirector.isEnabled ? "AI: BẬT" : "AI: Tắt")
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                    }
                    .foregroundStyle(camera.aiDirector.isEnabled ? .black : .white.opacity(0.8))
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .fastGlassCard(active: camera.aiDirector.isEnabled, tint: Color(hex: "#32ADE6"), cornerRadius: 999)
                }

                Button {
                    onClose()
                    onOpenSettings()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 9.5, weight: .bold))
                        Text("Cài đặt")
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                    }
                    .foregroundStyle(.black)
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .fastGlassCard(active: true, tint: goldTint, cornerRadius: 999)
                }

                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(.white.opacity(0.88))
                        .frame(width: 24, height: 24)
                        .fastGlassCard(active: false, tint: .white, cornerRadius: 999)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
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

                toolTile(
                    icon: "calendar.badge.clock",
                    title: "Date 90s",
                    value: camera.filmDateStampEnabled ? "BẬT" : "Tắt",
                    active: camera.filmDateStampEnabled,
                    tint: .orange
                ) {
                    camera.filmDateStampEnabled.toggle()
                    camera.savePreferences()
                    camera.showToast(camera.filmDateStampEnabled ? "Dấu ngày phim 90s: BẬT" : "Dấu ngày phim 90s: TẮT")
                }

                toolTile(
                    icon: "hand.raised.fingers.spread.fill",
                    title: "Chống rung",
                    value: camera.stabilizationEnabled ? "OIS" : "Tắt",
                    active: camera.stabilizationEnabled,
                    tint: Color(hex: "#32ADE6")
                ) {
                    camera.toggleStabilization()
                }

                toolTile(
                    icon: camera.isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill",
                    title: "Đèn quay",
                    value: camera.isTorchOn ? "BẬT" : "Tắt",
                    active: camera.isTorchOn,
                    tint: goldTint
                ) {
                    camera.toggleTorch()
                }

                toolTile(
                    icon: "speaker.wave.2.fill",
                    title: "Nút Vol",
                    value: camera.volumeShutterEnabled ? "Chụp" : "Tắt",
                    active: camera.volumeShutterEnabled,
                    tint: .green
                ) {
                    camera.volumeShutterEnabled.toggle()
                    camera.savePreferences()
                    camera.showToast(camera.volumeShutterEnabled ? "Bấm nút Âm lượng để chụp: BẬT" : "Nút Âm lượng: TẮT")
                }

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
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(active ? .black : .white.opacity(0.88))
                Text(title)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(active ? .black : .white)
                Text(value)
                    .font(.system(size: 8.5, weight: .heavy, design: .monospaced))
                    .foregroundStyle(active ? .black.opacity(0.72) : .white.opacity(0.58))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            // Zero nested .glassEffect() -> instant 120Hz animation!
            .fastGlassCard(active: active, tint: tint, cornerRadius: 13)
        }
    }
}
