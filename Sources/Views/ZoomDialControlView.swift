import SwiftUI
import UIKit

/// Apple Camera Pro / Leica-inspired Liquid Glass Swipe-to-Zoom Ruler & Focal Pill Bar:
/// - Swipe horizontally anywhere on the lens bar to smoothly glide from 0.5x (13mm) -> 10x (240mm)
///   with logarithmic precision and tactile haptic detents at key prime focal lengths.
/// - Still supports 1-tap smooth cinema-glide to 13 / 24 / 28 / 35 / 48 / 77mm presets,
///   then auto-collapses neatly after releasing your thumb.
struct ZoomDialControlView: View {
    @ObservedObject var camera: CameraManager

    @State private var isDraggingWheel = false
    @State private var dragStartLogZoom: Double = 0.0 // log2(displayZoom)
    @State private var lastHapticTick: Int = 0
    @State private var collapseWorkItem: DispatchWorkItem?

    private let goldTint = Color(hex: "#FFD60A")
    private let minZoom: Double = 0.5
    private let maxZoom: Double = 10.0

    // Major optical/prime focal stops shown as golden ticks on the ruler
    private let majorStops: [(zoom: Double, label: String)] = [
        (0.5, "0.5×"),
        (1.0, "1×"),
        (1.167, "28"),
        (1.458, "35"),
        (2.0, "2×"),
        (3.0, "3×"),
        (5.0, "5×"),
        (10.0, "10×")
    ]

    var body: some View {
        VStack(spacing: 6) {
            if isDraggingWheel {
                // Floating Live Readout Pill above the Glass Ruler (e.g. "1.8×  •  43mm")
                HStack(spacing: 5) {
                    Text(formattedZoomMultiplier(camera.displayZoom))
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(goldTint)
                    Text("•")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.45))
                    Text("\(camera.displayMillimeters)mm")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.92))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .liquidGlassPanel(cornerRadius: 999)
                .transition(.scale.combined(with: .opacity))
            }

            ZStack {
                if isDraggingWheel {
                    rulerDialView
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                } else {
                    compactPillBar
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                }
            }
            .contentShape(Rectangle())
            // Continuous 1-thumb horizontal swipe gesture works seamlessly alongside 1-tap preset buttons!
            .simultaneousGesture(
                DragGesture(minimumDistance: 7)
                    .onChanged { value in
                        // Portrait Mode uses exact hardware LiDAR Depth lenses (24mm 1x, 48mm 2x, 77mm 3x)
                        guard camera.captureMode != .portrait else { return }
                        if !isDraggingWheel {
                            collapseWorkItem?.cancel()
                            dragStartLogZoom = log2(max(minZoom, camera.displayZoom))
                            lastHapticTick = Int(round(dragStartLogZoom * 12.0))
                            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                                isDraggingWheel = true
                            }
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }

                        // Logarithmic zoom mapping: ~78pt drag = 1 full optical stop (2x)
                        // Dragging LEFT increases zoom (natural ruler pull), dragging RIGHT zooms out!
                        let deltaStops = Double(-value.translation.width / 78.0)
                        let minLog = log2(minZoom)
                        let maxLog = log2(maxZoom)
                        let nextLog = max(minLog, min(maxLog, dragStartLogZoom + deltaStops))
                        var nextZoom = pow(2.0, nextLog)

                        // Gentle magnetic snap around major optical lenses (0.5x, 1x, 2x, 3x)
                        for major in [0.5, 1.0, 2.0, 3.0] {
                            if abs(nextZoom - major) < major * 0.025 {
                                nextZoom = major
                                break
                            }
                        }

                        camera.setContinuousDisplayZoom(nextZoom)

                        // Tactile haptic clicks along the logarithmic scale
                        let currentTick = Int(round(log2(nextZoom) * 12.0))
                        if currentTick != lastHapticTick {
                            lastHapticTick = currentTick
                            let hitMajor = [0.5, 1.0, 2.0, 3.0, 5.0, 10.0].contains { abs(nextZoom - $0) < 0.03 }
                            if hitMajor {
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            } else {
                                UISelectionFeedbackGenerator().selectionChanged()
                            }
                        }
                    }
                    .onEnded { _ in
                        scheduleAutoCollapse()
                    }
            )
        }
    }

    // MARK: - Compact Liquid Glass Pill Bar (Tap to glide OR Swipe anywhere to open Ruler!)

    private var visiblePresets: [FocalLengthOption] {
        camera.captureMode == .portrait ? [.mm24, .mm48, .mm77] : FocalLengthOption.allCases
    }

    private var compactPillBar: some View {
        HStack(spacing: 3) {
            ForEach(visiblePresets) { lens in
                let targetZ = lens.relativeZoomFrom1x
                let isNearest = isClosestPreset(lens)
                Button {
                    camera.setFocalLength(lens)
                    UISelectionFeedbackGenerator().selectionChanged()
                } label: {
                    Text(
                        camera.captureMode == .portrait
                            ? (lens == .mm24 ? "1× 24mm" : (lens == .mm48 ? "2× 48mm" : "3× 77mm"))
                            : pillLabel(for: lens, isNearest: isNearest, targetZoom: targetZ)
                    )
                        .font(.system(size: 11, weight: isNearest ? .black : .semibold, design: .rounded))
                        .foregroundStyle(isNearest ? .black : .white.opacity(0.92))
                        .padding(.horizontal, isNearest ? 9.5 : 7.5)
                        .frame(height: 28)
                        .background {
                            if isNearest {
                                Capsule().fill(goldTint)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3.5)
        .liquidGlassPanel(cornerRadius: 999)
    }

    // MARK: - Expanded Sliding Logarithmic Zoom Ruler Wheel

    private var rulerDialView: some View {
        let dialWidth: CGFloat = 296
        let pxPerStop: CGFloat = 78.0
        let currentLog = CGFloat(log2(max(minZoom, camera.displayZoom)))
        let minLog = CGFloat(log2(minZoom))
        let maxLog = CGFloat(log2(maxZoom))

        return ZStack {
            // Sliding tick marks rendered via ultra-fast SwiftUI Canvas (120Hz, 0 view overhead!)
            Canvas { ctx, size in
                let centerX = size.width / 2.0
                let midY = size.height / 2.0

                // Draw minor ticks every 1/6th of a stop
                let totalTicks = Int(round((maxLog - minLog) * 6.0))
                for i in 0...totalTicks {
                    let tickLog = minLog + CGFloat(i) / 6.0
                    let x = centerX + (tickLog - currentLog) * pxPerStop
                    if x < 10 || x > size.width - 10 { continue }

                    // Fade opacity smoothly near left/right edges of the glass capsule
                    let distFromCenter = abs(x - centerX)
                    let edgeFade = max(0.0, min(1.0, (size.width / 2.0 - distFromCenter) / 42.0))

                    let isWholeStop = (i % 6 == 0)
                    let tickH: CGFloat = isWholeStop ? 13.0 : 7.0
                    let rect = CGRect(x: x - 0.75, y: midY - tickH / 2.0 - 3.0, width: isWholeStop ? 1.6 : 1.1, height: tickH)
                    ctx.fill(
                        Path(roundedRect: rect, cornerRadius: 1),
                        with: .color(isWholeStop ? Color.white.opacity(0.88 * edgeFade) : Color.white.opacity(0.38 * edgeFade))
                    )
                }

                // Draw major stop labels (0.5x, 1x, 28, 35, 2x, 3x, 5x, 10x)
                for stop in majorStops {
                    let sLog = CGFloat(log2(stop.zoom))
                    let x = centerX + (sLog - currentLog) * pxPerStop
                    if x < 18 || x > size.width - 18 { continue }
                    let distFromCenter = abs(x - centerX)
                    let edgeFade = max(0.0, min(1.0, (size.width / 2.0 - distFromCenter) / 36.0))
                    let isNearCenter = distFromCenter < 12

                    var text = AttributedString(stop.label)
                    text.font = .system(size: 8.5, weight: isNearCenter ? .black : .semibold, design: .rounded)
                    text.foregroundColor = isNearCenter ? goldTint : Color.white.opacity(0.70 * edgeFade)
                    ctx.draw(Text(text), at: CGPoint(x: x, y: size.height - 8.5))
                }
            }
            .frame(width: dialWidth, height: 40)

            // Fixed Center Golden Indicator Needle
            VStack(spacing: 0) {
                Capsule()
                    .fill(goldTint)
                    .frame(width: 2.4, height: 18)
                    .shadow(color: goldTint.opacity(0.7), radius: 4)
                Spacer(minLength: 0)
            }
            .padding(.top, 4)
            .frame(height: 40)
        }
        .frame(width: dialWidth, height: 40)
        .liquidGlassPanel(cornerRadius: 999)
    }

    // MARK: - Helpers

    private func scheduleAutoCollapse() {
        collapseWorkItem?.cancel()
        let item = DispatchWorkItem {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                isDraggingWheel = false
            }
        }
        collapseWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.35, execute: item)
    }

    private func formattedZoomMultiplier(_ z: Double) -> String {
        if abs(z - round(z)) < 0.04 && z >= 1.0 {
            return String(format: "%.0f×", round(z))
        }
        return String(format: "%.1f×", z)
    }

    private func isClosestPreset(_ option: FocalLengthOption) -> Bool {
        let z = camera.displayZoom
        var best: FocalLengthOption = .mm24
        var bestDiff = Double.greatestFiniteMagnitude
        for candidate in FocalLengthOption.allCases {
            let diff = abs(log2(max(0.5, z)) - log2(candidate.relativeZoomFrom1x))
            if diff < bestDiff {
                bestDiff = diff
                best = candidate
            }
        }
        return best == option
    }

    private func pillLabel(for lens: FocalLengthOption, isNearest: Bool, targetZoom: Double) -> String {
        guard isNearest else { return lens.rawValue }
        // If user swiped to a custom intermediate zoom (e.g. 42mm or 4.2x), display exact live focal/zoom!
        if abs(camera.displayZoom - targetZoom) > 0.06 {
            if camera.displayZoom >= 3.3 {
                return formattedZoomMultiplier(camera.displayZoom)
            }
            return "\(camera.displayMillimeters)mm"
        }
        return "\(lens.rawValue)mm"
    }
}
