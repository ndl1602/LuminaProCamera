import CoreImage
import Photos
import SwiftUI
import UIKit

/// Built-in GPU 148-LUT, Film Optics, 90s Date Stamp & Leica/Polaroid/35mm Film Photo Editor.
/// Works on ANY existing photo in your iPhone Library (NDLPro Cam, stock Camera, Sony ZV-E10, etc.)
/// and exports a full-resolution graded copy directly back to Photos.
struct PhotoEditorView: View {
    let originalImage: UIImage
    let asset: PHAsset?
    @ObservedObject var library: LUTLibrary
    let pipeline: ImagePipeline
    var onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var selectedGenre: LUTCategory = .all
    @State private var selectedLUT: LUTPreset = .none
    @State private var lutIntensity: Double = 0.85
    @State private var toneStyle = ToneStyle()
    @State private var filmLook = FilmLook()
    @State private var frameStyle: FrameStyle = .none
    @State private var dateStampEnabled = false
    @State private var aiAutoAdjustEnabled = false
    @State private var isRunningAI = false
    @State private var activeTab: EditorTab = .lut
    @State private var isComparingOriginal = false
    @State private var isSaving = false
    @State private var previewImage: UIImage?
    @State private var workBaseImage: UIImage?
    @State private var renderTask: Task<Void, Never>?
    @State private var statusMessage: String?

    private let goldTint = Color(hex: "#FFD60A")

    enum EditorTab: String, CaseIterable, Identifiable {
        case lut = "148 LUT"
        case tone = "Tone & Film"
        case frame = "Khung & Date"
        var id: String { rawValue }
    }

    private var filteredPresets: [LUTPreset] {
        library.presets(for: selectedGenre)
    }

    var body: some View {
        GeometryReader { geo in
            let screenW = geo.size.width

            ZStack {
                Color(hex: "#06070A").ignoresSafeArea()

                VStack(spacing: 0) {
                    // Top Liquid Glass Bar
                    HStack(spacing: 10) {
                        Button {
                            dismiss()
                        } label: {
                            Text("Hủy")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.9))
                                .padding(.horizontal, 12)
                                .frame(height: 32)
                                .liquidGlass()
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        // 1-Tap On-Device AI Auto-Enhance (Auto Exposure/WB + Smart Scene LUT!)
                        Button {
                            runAIAutoEnhance()
                        } label: {
                            HStack(spacing: 3.5) {
                                if isRunningAI {
                                    ProgressView().scaleEffect(0.7).tint(.black)
                                } else {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 11, weight: .bold))
                                }
                                Text(aiAutoAdjustEnabled ? "AI ĐÃ CHỈNH" : "AI Tự Chỉnh")
                                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                            }
                            .foregroundStyle(.black)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .liquidGlass(active: true, tint: aiAutoAdjustEnabled ? Color(hex: "#32ADE6") : goldTint)
                        }
                        .buttonStyle(.plain)
                        .disabled(isRunningAI)

                        // Hold-to-Compare Before / After
                        Text(isComparingOriginal ? "ẢNH GỐC" : "SO SÁNH")
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                            .foregroundStyle(isComparingOriginal ? .black : .white.opacity(0.9))
                            .padding(.horizontal, 9)
                            .frame(height: 30)
                            .liquidGlass(active: isComparingOriginal, tint: goldTint)
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { _ in
                                        if !isComparingOriginal {
                                            isComparingOriginal = true
                                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                        }
                                    }
                                    .onEnded { _ in
                                        isComparingOriginal = false
                                    }
                            )

                        Spacer()

                        Button {
                            exportFullResolution()
                        } label: {
                            HStack(spacing: 4) {
                                if isSaving {
                                    ProgressView().scaleEffect(0.75).tint(.black)
                                } else {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .black))
                                }
                                Text(isSaving ? "Đang lưu" : "Lưu ảnh")
                                    .font(.system(size: 12.5, weight: .black))
                            }
                            .foregroundStyle(.black)
                            .padding(.horizontal, 13)
                            .frame(height: 32)
                            .liquidGlass(active: true, tint: goldTint)
                        }
                        .buttonStyle(.plain)
                        .disabled(isSaving)
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 8)

                    // Live Graded Photo Canvas (100% unclipped)
                    ZStack {
                        let shown = isComparingOriginal
                            ? (workBaseImage ?? originalImage)
                            : (previewImage ?? workBaseImage ?? originalImage)

                        Image(uiImage: shown)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)

                        if let statusMessage {
                            Text(statusMessage)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .liquidGlassPanel(cornerRadius: 999)
                        }
                    }
                    .frame(maxWidth: screenW, maxHeight: .infinity)

                    // Bottom Liquid Glass Editing Deck
                    VStack(spacing: 10) {
                        // Editor Mode Tabs
                        HStack(spacing: 4) {
                            ForEach(EditorTab.allCases) { tab in
                                let active = (activeTab == tab)
                                Button {
                                    withAnimation(.easeInOut(duration: 0.16)) {
                                        activeTab = tab
                                    }
                                } label: {
                                    Text(tab.rawValue)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundStyle(active ? .black : .white.opacity(0.8))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 28)
                                        .background {
                                            if active { Capsule().fill(goldTint) }
                                        }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .liquidGlassPanel(cornerRadius: 999)
                        .padding(.horizontal, 14)

                        switch activeTab {
                        case .lut:
                            lutEditorSection
                        case .tone:
                            toneAndFilmSection
                        case .frame:
                            frameAndDateSection
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                    .frame(width: screenW)
                }
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .onAppear {
            prepareWorkingPreviewBase()
        }
    }

    // MARK: - Tab 1: 148 LUT Picker + Intensity

    private var lutEditorSection: some View {
        VStack(spacing: 8) {
            if selectedLUT.fileName != nil {
                HStack(spacing: 8) {
                    Text(selectedLUT.name.uppercased())
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(selectedLUT.accentColor)
                        .lineLimit(1)
                    Slider(value: $lutIntensity, in: 0...1)
                        .tint(selectedLUT.accentColor)
                        .onChange(of: lutIntensity) { _, _ in schedulePreviewRender() }
                    Text("\(Int(lutIntensity * 100))%")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 34, alignment: .trailing)
                }
                .padding(.horizontal, 14)
            }

            // 12 Genre Pills
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 6) {
                    ForEach(LUTCategory.allCases) { genre in
                        let active = (selectedGenre == genre)
                        Button {
                            selectedGenre = genre
                            UISelectionFeedbackGenerator().selectionChanged()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: genre.icon)
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text("\(genre.rawValue) (\(library.count(for: genre)))")
                                    .font(.system(size: 10, weight: active ? .bold : .medium))
                            }
                            .foregroundStyle(active ? .black : .white.opacity(0.85))
                            .padding(.horizontal, 9)
                            .frame(height: 25)
                            .fastGlassCard(active: active, tint: goldTint, cornerRadius: 999)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
            }
            .frame(height: 28)

            // Filtered LUT Cards
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 7) {
                    ForEach(filteredPresets) { preset in
                        let isSelected = (selectedLUT.id == preset.id)
                        Button {
                            selectedLUT = preset
                            UISelectionFeedbackGenerator().selectionChanged()
                            schedulePreviewRender()
                        } label: {
                            VStack(spacing: 1.5) {
                                HStack(spacing: 3.5) {
                                    Circle()
                                        .fill(preset.accentColor)
                                        .frame(width: 5.5, height: 5.5)
                                    Text(preset.category.uppercased())
                                        .font(.system(size: 7.5, weight: .bold))
                                        .foregroundStyle(isSelected ? .black.opacity(0.72) : .white.opacity(0.55))
                                }
                                Text(preset.name)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .lineLimit(1)
                                    .foregroundStyle(isSelected ? .black : .white)
                                Text(preset.subtitle)
                                    .font(.system(size: 8))
                                    .lineLimit(1)
                                    .foregroundStyle(isSelected ? .black.opacity(0.7) : .white.opacity(0.55))
                            }
                            .padding(.horizontal, 9.5)
                            .frame(height: 46)
                            .fastGlassCard(active: isSelected, tint: .white, cornerRadius: 12)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
            }
            .frame(height: 52)
        }
    }

    // MARK: - Tab 2: Tone & Film Optics

    private var toneAndFilmSection: some View {
        VStack(spacing: 6) {
            editorSlider("Độ sáng / Bóng", value: $toneStyle.tone, range: -1...1)
            editorSlider("Độ đậm màu", value: $toneStyle.color, range: -1...1)
            editorSlider("Ấm / Lạnh", value: $toneStyle.warmth, range: -1...1)
            editorSlider("Hạt Film Grain", value: $filmLook.grain, range: 0...1)
            editorSlider("Loang sáng Bloom", value: $filmLook.bloom, range: 0...1)
            editorSlider("Tối góc Vignette", value: $filmLook.vignette, range: 0...1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .liquidGlassPanel(cornerRadius: 18)
        .padding(.horizontal, 12)
    }

    private func editorSlider(_ label: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 112, alignment: .leading)
            Slider(value: value, in: range)
                .tint(goldTint)
                .onChange(of: value.wrappedValue) { _, _ in schedulePreviewRender() }
            Text("\(Int(value.wrappedValue * 100))")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(goldTint)
                .frame(width: 32, alignment: .trailing)
        }
    }

    // MARK: - Tab 3: EXIF Border Frames & 90s Date Stamp

    private var frameAndDateSection: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(FrameStyle.allCases) { style in
                        let active = (frameStyle == style)
                        Button {
                            frameStyle = style
                            UISelectionFeedbackGenerator().selectionChanged()
                            schedulePreviewRender()
                        } label: {
                            Text(style.rawValue)
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(active ? .black : .white)
                                .padding(.horizontal, 13)
                                .frame(height: 34)
                                .liquidGlass(active: active, tint: goldTint)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
            }

            HStack {
                Image(systemName: "calendar.badge.clock")
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Dấu ngày phim 90s ('26 12 17)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                    Text("Kiểu máy phim Contax T2 / Dazz Cam phát sáng cam")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Toggle("", isOn: $dateStampEnabled)
                    .labelsHidden()
                    .tint(.orange)
                    .onChange(of: dateStampEnabled) { _, _ in schedulePreviewRender() }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .liquidGlassPanel(cornerRadius: 16)
            .padding(.horizontal, 14)
        }
    }

    // MARK: - GPU Rendering & Full-Resolution Export

    private func prepareWorkingPreviewBase() {
        DispatchQueue.global(qos: .userInitiated).async {
            let maxSide: CGFloat = 1280
            let w = originalImage.size.width
            let h = originalImage.size.height
            let scale = min(1.0, maxSide / max(w, h, 1))
            let targetSize = CGSize(width: max(1, w * scale), height: max(1, h * scale))
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 1.0
            let normalized = UIGraphicsImageRenderer(size: targetSize, format: fmt).image { _ in
                originalImage.draw(in: CGRect(origin: .zero, size: targetSize))
            }
            DispatchQueue.main.async {
                self.workBaseImage = normalized
                self.previewImage = normalized
            }
        }
    }

    private func runAIAutoEnhance() {
        guard !isRunningAI, let base = workBaseImage, let cg = base.cgImage else { return }
        isRunningAI = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        DispatchQueue.global(qos: .userInitiated).async {
            let ci = CIImage(cgImage: cg)
            let result = AIDirectorEngine.analyzePhotoForAutoEnhance(ciImage: ci, library: library)
            DispatchQueue.main.async {
                self.aiAutoAdjustEnabled = true
                self.selectedLUT = result.recommendedLUT
                self.lutIntensity = result.recommendedIntensity
                self.toneStyle = result.suggestedTone
                self.filmLook = result.suggestedFilm
                self.isRunningAI = false
                self.statusMessage = result.summaryText
                self.schedulePreviewRender()
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                    if self.statusMessage == result.summaryText {
                        self.statusMessage = nil
                    }
                }
            }
        }
    }

    private func schedulePreviewRender() {
        renderTask?.cancel()
        guard let base = workBaseImage else { return }

        let preset = selectedLUT
        let intensity = lutIntensity
        let tone = toneStyle
        let film = filmLook
        let frame = frameStyle
        let stamp = dateStampEnabled
        let useAIAuto = aiAutoAdjustEnabled
        let captureDate = asset?.creationDate ?? Date()

        renderTask = Task.detached(priority: .userInitiated) {
            try? await Task.sleep(nanoseconds: 25_000_000) // 25ms debounce for smooth slider drag
            if Task.isCancelled { return }
            let rendered = renderImage(
                source: base,
                preset: preset,
                intensity: intensity,
                tone: tone,
                film: film,
                frame: frame,
                dateStamp: stamp,
                applyAIAuto: useAIAuto,
                date: captureDate
            )
            if Task.isCancelled { return }
            await MainActor.run {
                self.previewImage = rendered
            }
        }
    }

    private func exportFullResolution() {
        guard !isSaving else { return }
        isSaving = true
        let preset = selectedLUT
        let intensity = lutIntensity
        let tone = toneStyle
        let film = filmLook
        let frame = frameStyle
        let stamp = dateStampEnabled
        let useAIAuto = aiAutoAdjustEnabled
        let captureDate = asset?.creationDate ?? Date()

        DispatchQueue.global(qos: .userInitiated).async {
            // Normalize original orientation cleanly first
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 1.0
            let upright = UIGraphicsImageRenderer(size: originalImage.size, format: fmt).image { _ in
                originalImage.draw(in: CGRect(origin: .zero, size: originalImage.size))
            }

            let finalImg = renderImage(
                source: upright,
                preset: preset,
                intensity: intensity,
                tone: tone,
                film: film,
                frame: frame,
                dateStamp: stamp,
                applyAIAuto: useAIAuto,
                date: captureDate
            )

            guard let jpegData = finalImg.jpegData(compressionQuality: 0.95) else {
                DispatchQueue.main.async { self.isSaving = false }
                return
            }

            PHPhotoLibrary.shared().performChanges {
                let req = PHAssetCreationRequest.forAsset()
                req.addResource(with: .photo, data: jpegData, options: nil)
            } completionHandler: { success, _ in
                DispatchQueue.main.async {
                    self.isSaving = false
                    if success {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        self.statusMessage = "Đã lưu bản chỉnh màu vào Ảnh!"
                        self.onSaved()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
                            self.dismiss()
                        }
                    } else {
                        self.statusMessage = "Lỗi lưu ảnh — kiểm tra quyền Thư viện"
                    }
                }
            }
        }
    }

    private func renderImage(
        source: UIImage,
        preset: LUTPreset,
        intensity: Double,
        tone: ToneStyle,
        film: FilmLook,
        frame: FrameStyle,
        dateStamp: Bool,
        applyAIAuto: Bool,
        date: Date
    ) -> UIImage {
        var resultImage = source

        if let cg = source.cgImage {
            var ciInput = CIImage(cgImage: cg)
            if applyAIAuto {
                ciInput = AIDirectorEngine.applyCoreImageAutoAdjustments(to: ciInput)
            }
            let parsed = library.parsedLUT(for: preset)
            let processed = pipeline.process(
                image: ciInput,
                lut: parsed,
                lutIntensity: intensity,
                toneStyle: tone,
                filmLook: film
            )
            if let outCG = pipeline.ciContext.createCGImage(processed, from: processed.extent) {
                resultImage = UIImage(cgImage: outCG)
            }
        }

        if dateStamp {
            resultImage = FrameRenderer.applyFilmDateStamp(to: resultImage, date: date)
        }

        if frame != .none {
            let df = DateFormatter()
            df.dateFormat = "yyyy.MM.dd"
            let exif = PhotoExifMetadata(
                focalLength: "24mm",
                aperture: "f/1.78",
                shutter: "1/120",
                iso: 100,
                lutName: preset.name,
                dateString: df.string(from: date)
            )
            resultImage = FrameRenderer.apply(frame: frame, to: resultImage, exif: exif)
        }

        return resultImage
    }
}
