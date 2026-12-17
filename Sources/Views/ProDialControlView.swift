import SwiftUI

/// Pro Manual Control Panel: Live Luminance Histogram, Focus Peaking, and
/// Camera-Control-inspired tactile dial for EV / ISO / Shutter / Kelvin WB / Manual Focus.
struct ProDialControlView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject private var telemetry: ProTelemetry

    init(camera: CameraManager) {
        self.camera = camera
        self.telemetry = camera.proTelemetry
    }

    private let shutterPresets: [Double] = [
        1.0 / 4000, 1.0 / 2000, 1.0 / 1000, 1.0 / 500, 1.0 / 250,
        1.0 / 120, 1.0 / 60, 1.0 / 30, 1.0 / 15, 1.0 / 8, 1.0 / 4, 0.5
    ]

    var body: some View {
        VStack(spacing: 8) {
            // Top Telemetry Row: Mini Histogram + Live ISO/SS + Peaking + Auto Reset
            HStack(spacing: 10) {
                HistogramView(bins: telemetry.histogramBins)
                    .frame(width: 78, height: 26)

                HStack(spacing: 8) {
                    Text("ISO \(telemetry.liveISO)")
                    Text(telemetry.liveShutterLabel)
                }
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.8))

                Spacer()

                // Highlight Clipping Zebra Warning Toggle (for Apple Log / bright skies)
                Button {
                    camera.zebraStripesEnabled.toggle()
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Text("ZEBRA")
                        .font(.system(size: 9.5, weight: .black))
                        .foregroundStyle(camera.zebraStripesEnabled ? .white : .red.opacity(0.9))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(camera.zebraStripesEnabled ? Color.red : Color.red.opacity(0.18))
                        .clipShape(Capsule())
                }

                if camera.activeProParam == .focus {
                    Button {
                        camera.focusPeakingEnabled.toggle()
                        camera.syncRenderState()
                    } label: {
                        Text("PEAK")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(camera.focusPeakingEnabled ? .black : .green)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(camera.focusPeakingEnabled ? Color.green : Color.green.opacity(0.18))
                            .clipShape(Capsule())
                    }
                }

                Button {
                    resetActiveParameter()
                } label: {
                    Text("AUTO")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(isCurrentAuto ? .black : .yellow)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(isCurrentAuto ? Color.yellow : Color.yellow.opacity(0.16))
                        .clipShape(Capsule())
                }

                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        camera.isProMode = false
                        camera.savePreferences()
                    }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .black))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.14))
                        .clipShape(Circle())
                }
            }

            // Parameter Selector Pills (EV, ISO, SS, WB, MF)
            HStack(spacing: 6) {
                ForEach(ProDialParameter.allCases) { param in
                    Button {
                        camera.activeProParam = param
                        UISelectionFeedbackGenerator().selectionChanged()
                    } label: {
                        VStack(spacing: 2) {
                            Text(param.rawValue)
                                .font(.system(size: 10, weight: .bold))
                            Text(shortValue(for: param))
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                        }
                        .foregroundStyle(camera.activeProParam == param ? .black : .white.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(camera.activeProParam == param ? Color.yellow : Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }

            // Active Precision Slider / Dial
            activeDialSlider
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .liquidGlassPanel(cornerRadius: 20)
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var activeDialSlider: some View {
        switch camera.activeProParam {
        case .ev:
            HStack(spacing: 8) {
                Text("-2.0").font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.5))
                Slider(
                    value: Binding(
                        get: { camera.evBias },
                        set: { camera.setEVBias($0) }
                    ),
                    in: -2.0...2.0,
                    step: 0.1
                )
                .tint(.yellow)
                Text("+2.0").font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.5))
            }

        case .iso:
            HStack(spacing: 8) {
                Text("\(Int(camera.minISO))").font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.5))
                Slider(
                    value: Binding(
                        get: { Double(camera.isoValue) },
                        set: { camera.setManualISO(Float($0)) }
                    ),
                    in: Double(camera.minISO)...Double(max(camera.minISO + 10, camera.maxISO))
                )
                .tint(.yellow)
                Text("\(Int(camera.maxISO))").font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.5))
            }

        case .shutter:
            HStack(spacing: 8) {
                Text("1/4000").font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.5))
                Slider(
                    value: Binding(
                        get: { Double(nearestShutterIndex) },
                        set: { idx in
                            let i = max(0, min(shutterPresets.count - 1, Int(round(idx))))
                            camera.setManualShutter(shutterPresets[i])
                        }
                    ),
                    in: 0...Double(shutterPresets.count - 1),
                    step: 1
                )
                .tint(.yellow)
                Text("0.5s").font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.5))
            }

        case .kelvin:
            HStack(spacing: 8) {
                Text("2500K").font(.system(size: 10, design: .monospaced)).foregroundStyle(.cyan.opacity(0.8))
                Slider(
                    value: Binding(
                        get: { Double(camera.wbKelvin) },
                        set: { camera.setManualKelvin(Float($0)) }
                    ),
                    in: 2500...8500,
                    step: 100
                )
                .tint(.orange)
                Text("8500K").font(.system(size: 10, design: .monospaced)).foregroundStyle(.orange.opacity(0.9))
            }

        case .focus:
            HStack(spacing: 8) {
                Image(systemName: "camera.macro")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.6))
                Slider(
                    value: Binding(
                        get: { Double(camera.lensPosition) },
                        set: { camera.setManualFocus(Float($0)) }
                    ),
                    in: 0.0...1.0
                )
                .tint(.green)
                Image(systemName: "mountain.2.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    private var nearestShutterIndex: Int {
        var bestIdx = 5
        var bestDiff = Double.greatestFiniteMagnitude
        for (i, val) in shutterPresets.enumerated() {
            let diff = abs(val - camera.shutterSpeedSeconds)
            if diff < bestDiff {
                bestDiff = diff
                bestIdx = i
            }
        }
        return bestIdx
    }

    private var isCurrentAuto: Bool {
        switch camera.activeProParam {
        case .ev: return abs(camera.evBias) < 0.05 && !camera.isManualExposure
        case .iso, .shutter: return !camera.isManualExposure
        case .kelvin: return !camera.isManualWB
        case .focus: return !camera.isManualFocus
        }
    }

    private func resetActiveParameter() {
        switch camera.activeProParam {
        case .ev, .iso, .shutter:
            camera.resetAutoExposure()
        case .kelvin:
            camera.resetAutoWB()
        case .focus:
            camera.resetAutoFocus()
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func shortValue(for param: ProDialParameter) -> String {
        switch param {
        case .ev:
            return String(format: "%+.1f", camera.evBias)
        case .iso:
            return camera.isManualExposure ? "\(Int(camera.isoValue))" : "AUTO"
        case .shutter:
            if !camera.isManualExposure { return "AUTO" }
            let s = camera.shutterSpeedSeconds
            return s >= 0.5 ? String(format: "%.1fs", s) : "1/\(max(1, Int(round(1.0 / s))))"
        case .kelvin:
            return camera.isManualWB ? "\(Int(camera.wbKelvin))K" : "AWB"
        case .focus:
            return camera.isManualFocus ? String(format: "%.2f", camera.lensPosition) : "AF"
        }
    }
}

// MARK: - Mini Live Histogram

struct HistogramView: View {
    let bins: [Float]

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: 1) {
                ForEach(Array(bins.enumerated()), id: \.offset) { _, val in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.white.opacity(0.75))
                        .frame(height: max(1, CGFloat(val) * geo.size.height))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(2)
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }
}
