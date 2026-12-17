import CoreImage
import Foundation
import QuartzCore
import Vision

// MARK: - Live AI Scene & Composition Advice

struct AISceneSuggestion: Equatable {
    let sceneName: String
    let sceneIcon: String
    let recommendedLUTIDs: [String]
    let framingTip: String
    let recommendedFocal: FocalLengthOption?
}

struct AIAutoEnhanceResult {
    let sceneLabel: String
    let recommendedLUT: LUTPreset
    let recommendedIntensity: Double
    let suggestedTone: ToneStyle
    let suggestedFilm: FilmLook
    let summaryText: String
}

/// 100% On-Device Neural Engine AI Photography Director for iPhone 15 Pro:
/// - Real-time Scene Recognition (`VNClassifyImageRequest`) + Face Framing Coach (`VNDetectFaceRectanglesRequest`)
/// - Instant 1-tap LUT recommendations matched to your 148-LUT catalog
/// - Smart 1-tap Photo Auto-Enhance (`autoAdjustmentFilters` + AI scene LUT pairing)
final class AIDirectorEngine: ObservableObject {
    @Published var isEnabled: Bool = true
    @Published var suggestion: AISceneSuggestion?
    /// Normalized Vision face rect (origin bottom-left, 0..1) for live AI Face Tracking reticle
    @Published var trackedFaceRect: CGRect?

    private let aiQueue = DispatchQueue(label: "com.ndl.procam.ai.director", qos: .utility)
    private let lock = NSLock()
    private var isAnalyzing = false
    private var lastAnalysisTime: CFTimeInterval = 0

    func reset() {
        DispatchQueue.main.async {
            self.trackedFaceRect = nil
        }
    }

    /// Runs throttled (~1.2s interval) off-main-thread Vision analysis so preview stays locked at 60/120Hz.
    func analyzeLiveFrame(pixelBuffer: CVPixelBuffer, isPortraitMode: Bool) {
        guard isEnabled else { return }
        let now = CACurrentMediaTime()
        lock.lock()
        let interval = isPortraitMode ? 0.65 : 1.25
        if isAnalyzing || (now - lastAnalysisTime) < interval {
            lock.unlock()
            return
        }
        isAnalyzing = true
        lock.unlock()

        aiQueue.async { [weak self] in
            guard let self else { return }
            defer {
                self.lock.lock()
                self.lastAnalysisTime = CACurrentMediaTime()
                self.isAnalyzing = false
                self.lock.unlock()
            }

            let luma = self.sampleAverageBrightness(pixelBuffer)
            let faceReq = VNDetectFaceRectanglesRequest()
            let classifyReq = VNClassifyImageRequest()
            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
            try? handler.perform([faceReq, classifyReq])

            let faces = faceReq.results ?? []
            let primaryFace = faces.max(by: { ($0.boundingBox.width * $0.boundingBox.height) < ($1.boundingBox.width * $1.boundingBox.height) })

            let topLabels: [String] = (classifyReq.results ?? [])
                .filter { $0.confidence > 0.22 }
                .prefix(8)
                .map { $0.identifier.lowercased() }

            let nextSuggestion = Self.buildSuggestion(
                labels: topLabels,
                faceRect: primaryFace?.boundingBox,
                faceCount: faces.count,
                avgLuma: luma,
                isPortraitMode: isPortraitMode
            )

            DispatchQueue.main.async {
                self.trackedFaceRect = primaryFace?.boundingBox
                if self.suggestion != nextSuggestion {
                    self.suggestion = nextSuggestion
                }
            }
        }
    }

    // MARK: - AI Auto-Enhance for Any Existing Photo (in PhotoEditorView)

    static func analyzePhotoForAutoEnhance(ciImage: CIImage, library: LUTLibrary) -> AIAutoEnhanceResult {
        let faceReq = VNDetectFaceRectanglesRequest()
        let classifyReq = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(ciImage: ciImage, options: [:])
        try? handler.perform([faceReq, classifyReq])

        let faces = faceReq.results ?? []
        let labels = (classifyReq.results ?? [])
            .filter { $0.confidence > 0.20 }
            .prefix(8)
            .map { $0.identifier.lowercased() }

        // Estimate average brightness via CIAreaAverage
        let avgLuma = estimateCIImageLuma(ciImage)

        let sug = buildSuggestion(
            labels: labels,
            faceRect: faces.first?.boundingBox,
            faceCount: faces.count,
            avgLuma: avgLuma,
            isPortraitMode: !faces.isEmpty
        )

        let chosenLUT = sug.recommendedLUTIDs
            .compactMap { id in library.presets.first(where: { $0.id == id }) }
            .first ?? library.presets.first(where: { $0.id == "fuji_classic_chrome" }) ?? .none

        // Calibrate smart subtle tone lift based on image exposure
        var tone = ToneStyle()
        if avgLuma < 0.28 {
            tone.tone = 0.24
            tone.color = 0.08
        } else if avgLuma > 0.72 {
            tone.tone = -0.14
            tone.color = 0.10
        } else {
            tone.tone = 0.06
            tone.color = 0.12
        }

        let film = FilmLook(
            grain: faces.isEmpty ? 0.08 : 0.04,
            bloom: avgLuma < 0.35 ? 0.18 : 0.08,
            vignette: 0.08
        )

        let intensity = !faces.isEmpty ? 0.78 : 0.85
        let summary = "AI nhận diện: \(sug.sceneName) • Cân sáng tự động + \(chosenLUT.name) \(Int(intensity * 100))%"

        return AIAutoEnhanceResult(
            sceneLabel: sug.sceneName,
            recommendedLUT: chosenLUT,
            recommendedIntensity: intensity,
            suggestedTone: tone,
            suggestedFilm: film,
            summaryText: summary
        )
    }

    static func applyCoreImageAutoAdjustments(to image: CIImage) -> CIImage {
        let filters = image.autoAdjustmentFilters(options: [
            .redEye: false,
            .enhance: true
        ])
        var output = image
        for filter in filters {
            filter.setValue(output, forKey: kCIInputImageKey)
            if let next = filter.outputImage {
                output = next
            }
        }
        return output
    }

    // MARK: - Scene Classification Rules -> 148-LUT Mapping + Composition Coaching

    private static func buildSuggestion(
        labels: [String],
        faceRect: CGRect?,
        faceCount: Int,
        avgLuma: Double,
        isPortraitMode: Bool
    ) -> AISceneSuggestion {
        let joined = labels.joined(separator: " ")

        func matches(_ keywords: [String]) -> Bool {
            keywords.contains { joined.contains($0) }
        }

        let hasPerson = (faceCount > 0) || matches(["person", "face", "portrait", "human", "smile", "selfie", "people"])
        let isFoodOrCafe = matches(["food", "coffee", "cafe", "drink", "cup", "dessert", "cake", "plate", "restaurant", "tea", "meal", "bread", "latte"])
        let isSkyOrSea = matches(["sky", "cloud", "ocean", "sea", "beach", "coast", "water", "sunset", "sunrise", "horizon"])
        let isNature = matches(["tree", "forest", "plant", "flower", "leaf", "mountain", "park", "garden", "grass", "foliage"])
        let isCityStreet = matches(["building", "street", "road", "city", "car", "architecture", "urban", "bridge", "sign", "alley"])
        let isDark = avgLuma < 0.28
        let isVeryBright = avgLuma > 0.68

        // 1. Portrait / People Scenarios
        if hasPerson || isPortraitMode {
            let framingTip = computePortraitFramingTip(faceRect: faceRect, faceCount: faceCount)
            if isDark {
                return AISceneSuggestion(
                    sceneName: "Chân dung đêm / Thiếu sáng",
                    sceneIcon: "moon.stars.fill",
                    recommendedLUTIDs: ["night_flash_portrait", "douyin_night_glow", "kodak_portra_800"],
                    framingTip: framingTip,
                    recommendedFocal: .mm48
                )
            } else if isFoodOrCafe {
                return AISceneSuggestion(
                    sceneName: "Chân dung quán Cafe",
                    sceneIcon: "cup.and.saucer.fill",
                    recommendedLUTIDs: ["cafe_portrait_warm", "warm_indoor_tungsten", "korean_studio_soft"],
                    framingTip: framingTip,
                    recommendedFocal: .mm48
                )
            } else if isVeryBright || matches(["sunset", "sun", "backlight"]) {
                return AISceneSuggestion(
                    sceneName: "Chân dung ngược nắng",
                    sceneIcon: "sun.max.fill",
                    recommendedLUTIDs: ["sunlight_backlit_hair", "golden_skin_glow", "peach_milk_portrait"],
                    framingTip: framingTip,
                    recommendedFocal: .mm48
                )
            } else if isNature {
                return AISceneSuggestion(
                    sceneName: "Chân dung ngoại cảnh cây xanh",
                    sceneIcon: "leaf.fill",
                    recommendedLUTIDs: ["japanese_film_girl", "soft_pink_sakura", "fuji_astia_soft"],
                    framingTip: framingTip,
                    recommendedFocal: .mm77
                )
            } else {
                return AISceneSuggestion(
                    sceneName: faceCount > 1 ? "Chân dung cặp đôi / Nhóm" : "Chân dung tôn da",
                    sceneIcon: "person.crop.circle.fill",
                    recommendedLUTIDs: ["peach_milk_portrait", "seoul_soft_portrait", "kodak_portra_400"],
                    framingTip: framingTip,
                    recommendedFocal: .mm48
                )
            }
        }

        // 2. Food & Coffee
        if isFoodOrCafe {
            return AISceneSuggestion(
                sceneName: "Cafe & Đồ ăn",
                sceneIcon: "cup.and.saucer.fill",
                recommendedLUTIDs: ["food_coffee_pop", "cafe_warm_cozy", "matcha_latte_soft"],
                framingTip: "Chụp góc nghiêng 45° hoặc từ trên xuống 90° (Flatlay) với tiêu cự 48mm",
                recommendedFocal: .mm48
            )
        }

        // 3. Night / Low-light Street
        if isDark {
            return AISceneSuggestion(
                sceneName: "Phố đêm & Ánh đèn",
                sceneIcon: "moon.stars.fill",
                recommendedLUTIDs: ["cinestill_800t", "hongkong_neon_2046", "lowlight_clean_night"],
                framingTip: "Hạ EV nhẹ -0.3 đến -0.7 để đèn phố không bị cháy sáng",
                recommendedFocal: .mm24
            )
        }

        // 4. Sky, Sea, Clouds & Sunset
        if isSkyOrSea {
            if matches(["sunset", "sunrise"]) {
                return AISceneSuggestion(
                    sceneName: "Hoàng hôn rực rỡ",
                    sceneIcon: "sunset.fill",
                    recommendedLUTIDs: ["golden_hour", "bali_sunset_glow", "anamorphic_sunset"],
                    framingTip: "Đặt đường chân trời ở vạch 1/3 dưới để lấy trọn mây trời",
                    recommendedFocal: .mm24
                )
            }
            return AISceneSuggestion(
                sceneName: "Trời xanh & Biển",
                sceneIcon: "cloud.sun.fill",
                recommendedLUTIDs: ["okinawa_clear_sea", "tokyo_airy", "fuji_velvia_50"],
                framingTip: "Giữ thước chân trời thẳng, dùng 13mm hoặc 24mm lấy toàn cảnh",
                recommendedFocal: .mm24
            )
        }

        // 5. Nature, Forest, Mountain
        if isNature {
            return AISceneSuggestion(
                sceneName: "Thiên nhiên & Cây cối",
                sceneIcon: "leaf.fill",
                recommendedLUTIDs: ["dalat_misty", "kyoto_matcha", "hagiang_epic_green"],
                framingTip: "Chụp xuyên qua tán lá ở tiền cảnh để tạo chiều sâu điện ảnh",
                recommendedFocal: .mm35
            )
        }

        // 6. City Street & Architecture
        if isCityStreet {
            return AISceneSuggestion(
                sceneName: "Đường phố & Kiến trúc",
                sceneIcon: "building.2.fill",
                recommendedLUTIDs: ["fuji_classic_chrome", "ricoh_gr_positive", "leica_look_m11"],
                framingTip: "Căn các đường thẳng song song lưới 3×3, tiêu cự 28mm–35mm cực chất",
                recommendedFocal: .mm35
            )
        }

        // 7. General Daylight / Lifestyle
        return AISceneSuggestion(
            sceneName: "Đời thường tự nhiên",
            sceneIcon: "sparkles",
            recommendedLUTIDs: ["fuji_reala_ace", "kodak_gold_200", "threads_clean_film"],
            framingTip: "Đặt chủ thể tại 1 trong 4 giao điểm lưới 3×3 để ảnh cân đối",
            recommendedFocal: .mm28
        )
    }

    private static func computePortraitFramingTip(faceRect: CGRect?, faceCount: Int) -> String {
        guard let box = faceRect else {
            return "Đưa khuôn mặt vào vùng 1/3 trên khung hình để lấy nét & xóa phông nét nhất"
        }
        // Vision boundingBox: origin is bottom-left (y=1 is top of photo, y=0 is bottom)
        let faceTop = box.maxY
        let faceCenterY = box.midY
        let faceCenterX = box.midX
        let faceWidth = box.width

        if faceTop > 0.94 {
            return "Hạ máy nhẹ xuống — sát mép trên quá, chừa thoáng đỉnh đầu nhé!"
        }
        if faceWidth > 0.52 {
            return "Đang hơi gần — lùi nhẹ 1 bước để mặt thon gọn & xóa phông sâu hơn"
        }
        if faceCenterY < 0.42 {
            return "Đưa khuôn mặt cao lên gần vạch 1/3 trên để bố cục cân đối hơn"
        }
        if faceCenterX < 0.22 || faceCenterX > 0.78 {
            return "Kéo chủ thể vào gần trục 1/3 giữa khung hình"
        }
        return faceCount > 1
            ? "Bố cục nhóm chuẩn đẹp — Giữ vững máy & bấm chụp! ✓"
            : "Góc mặt & ánh sáng chuẩn chân dung — Bấm chụp ngay! ✓"
    }

    // MARK: - Fast Brightness Sampling (Zero GPU Allocation)

    private func sampleAverageBrightness(_ pixelBuffer: CVPixelBuffer) -> Double {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return 0.5 }

        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bpr = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        var sum: Double = 0
        var count: Double = 0
        let stepY = max(1, height / 16)
        let stepX = max(1, width / 16)

        for y in stride(from: 0, to: height, by: stepY) {
            let row = ptr + y * bpr
            for x in stride(from: 0, to: width, by: stepX) {
                let offset = x * 4 // 32BGRA
                let b = Double(row[offset])
                let g = Double(row[offset + 1])
                let r = Double(row[offset + 2])
                sum += (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
                count += 1
            }
        }
        return count > 0 ? sum / count : 0.5
    }

    private static func estimateCIImageLuma(_ image: CIImage) -> Double {
        let avg = CIFilter.areaAverage()
        avg.inputImage = image
        avg.extent = image.extent
        guard let out = avg.outputImage else { return 0.5 }
        var px = [UInt8](repeating: 128, count: 4)
        CIContext(options: [.cacheIntermediates: false]).render(
            out,
            toBitmap: &px,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: nil
        )
        return (0.299 * Double(px[0]) + 0.587 * Double(px[1]) + 0.114 * Double(px[2])) / 255.0
    }
}
