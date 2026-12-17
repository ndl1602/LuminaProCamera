import CoreImage
import Foundation
import QuartzCore
import Vision

// MARK: - Live AI Scene & Multi-LUT Advice

struct AISceneSuggestion: Equatable {
    let sceneName: String
    let sceneIcon: String
    let recommendedLUTIDs: [String] // Top 4–5 spot-on LUTs from our 148-LUT library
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

private struct FrameColorMetrics {
    let avgLuma: Double
    let topLuma: Double
    let warmth: Double        // (R - B) / 255
    let greenDominance: Double
    let topBlueRatio: Double
    let highlightFraction: Double
}

/// 100% On-Device Neural Engine AI Photography Director (v3.4 Multi-Signal Edition):
/// Combines Vision Scene Classification + Face Detection + Real RGB/Top-Sky/Highlight Color Analysis
/// to accurately identify 16 real-world scenarios and suggest 4–5 tailored LUTs each!
final class AIDirectorEngine: ObservableObject {
    @Published var isEnabled: Bool = true
    @Published var suggestion: AISceneSuggestion?
    @Published var trackedFaceRect: CGRect?

    /// Set true while any modal sheet is open so sheets animate at 120Hz with zero Neural Engine contention
    var isPausedForModal: Bool = false

    private let aiQueue = DispatchQueue(label: "com.ndl.procam.ai.director", qos: .utility)
    private let lock = NSLock()
    private var isAnalyzing = false
    private var lastAnalysisTime: CFTimeInterval = 0

    func reset() {
        DispatchQueue.main.async {
            self.trackedFaceRect = nil
        }
    }

    func analyzeLiveFrame(pixelBuffer: CVPixelBuffer, isPortraitMode: Bool) {
        guard isEnabled, !isPausedForModal else { return }
        let now = CACurrentMediaTime()
        lock.lock()
        let interval = isPortraitMode ? 0.75 : 1.35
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

            let metrics = self.sampleColorMetrics(pixelBuffer)
            let faceReq = VNDetectFaceRectanglesRequest()
            let classifyReq = VNClassifyImageRequest()
            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
            try? handler.perform([faceReq, classifyReq])

            let faces = faceReq.results ?? []
            let primaryFace = faces.max(by: { ($0.boundingBox.width * $0.boundingBox.height) < ($1.boundingBox.width * $1.boundingBox.height) })

            let topLabels: [String] = (classifyReq.results ?? [])
                .filter { $0.confidence > 0.16 }
                .prefix(12)
                .map { $0.identifier.lowercased() }

            let nextSuggestion = Self.buildSuggestion(
                labels: topLabels,
                faceRect: primaryFace?.boundingBox,
                faceCount: faces.count,
                metrics: metrics,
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
            .filter { $0.confidence > 0.16 }
            .prefix(12)
            .map { $0.identifier.lowercased() }

        let avgLuma = estimateCIImageLuma(ciImage)
        let metrics = FrameColorMetrics(
            avgLuma: avgLuma,
            topLuma: avgLuma,
            warmth: 0,
            greenDominance: 0,
            topBlueRatio: 0,
            highlightFraction: 0
        )

        let sug = buildSuggestion(
            labels: labels,
            faceRect: faces.first?.boundingBox,
            faceCount: faces.count,
            metrics: metrics,
            isPortraitMode: !faces.isEmpty
        )

        let chosenLUT = sug.recommendedLUTIDs
            .compactMap { id in library.presets.first(where: { $0.id == id }) }
            .first ?? library.presets.first(where: { $0.id == "fuji_reala_ace" }) ?? .none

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
        let summary = "AI: \(sug.sceneName) • Cân sáng + \(chosenLUT.name) \(Int(intensity * 100))%"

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

    // MARK: - 16-Scenario Multi-Signal Classifier -> 5 Curated LUTs Per Scene

    private static func buildSuggestion(
        labels: [String],
        faceRect: CGRect?,
        faceCount: Int,
        metrics: FrameColorMetrics,
        isPortraitMode: Bool
    ) -> AISceneSuggestion {
        let joined = labels.joined(separator: " ")

        func matches(_ keywords: [String]) -> Bool {
            keywords.contains { joined.contains($0) }
        }

        let hasFace = faceCount > 0
        let hasPerson = hasFace || matches(["person", "face", "portrait", "human", "smile", "selfie", "people", "clothing"])
        let isFoodOrCafe = matches(["food", "coffee", "cafe", "drink", "cup", "dessert", "cake", "plate", "restaurant", "tea", "meal", "bread", "latte", "dish", "beverage", "bowl"])
        let isProductOrDesk = matches(["electronics", "computer", "laptop", "desk", "bottle", "gadget", "device", "phone", "keyboard", "monitor", "cosmetic", "perfume", "box", "product", "tableware", "speaker", "container"])
        let isPet = matches(["dog", "cat", "pet", "animal", "puppy", "kitten", "bird"])
        let isFlower = matches(["flower", "blossom", "petal", "rose", "bouquet", "sakura"])
        let isSkyOrSea = matches(["sky", "cloud", "ocean", "sea", "beach", "coast", "water", "horizon", "wave", "island"]) || metrics.topBlueRatio > 0.14
        let isSunset = matches(["sunset", "sunrise", "dusk", "dawn", "twilight"]) || (metrics.warmth > 0.12 && metrics.topLuma > 0.45)
        let isNature = matches(["tree", "forest", "plant", "leaf", "mountain", "park", "garden", "grass", "foliage", "hill", "pine"]) || metrics.greenDominance > 0.08
        let isCityStreet = matches(["building", "street", "road", "city", "car", "architecture", "urban", "bridge", "sign", "alley", "vehicle", "traffic"])
        let isDark = metrics.avgLuma < 0.27
        let isBacklit = (metrics.topLuma - metrics.avgLuma) > 0.24 && metrics.topLuma > 0.62
        let isWarmIndoor = metrics.warmth > 0.075 && !isSkyOrSea && !isNature

        // 1. PORTRAIT SCENARIOS (only trigger when a person/face is actually present!)
        if hasPerson {
            let framingTip = computePortraitFramingTip(faceRect: faceRect, faceCount: faceCount)

            if isDark {
                return AISceneSuggestion(
                    sceneName: "Chân dung đêm / Thiếu sáng",
                    sceneIcon: "moon.stars.fill",
                    recommendedLUTIDs: ["night_flash_portrait", "douyin_night_glow", "kodak_portra_800", "film_flash_90s", "cinestill_800t"],
                    framingTip: framingTip,
                    recommendedFocal: .mm48
                )
            }
            if isBacklit || isSunset {
                return AISceneSuggestion(
                    sceneName: "Chân dung ngược nắng / Chiều",
                    sceneIcon: "sun.max.fill",
                    recommendedLUTIDs: ["sunlight_backlit_hair", "golden_skin_glow", "warm_honey_bride", "peach_milk_portrait", "dreamy_pastel_muse"],
                    framingTip: framingTip,
                    recommendedFocal: .mm48
                )
            }
            if isFoodOrCafe || isWarmIndoor {
                return AISceneSuggestion(
                    sceneName: "Chân dung Cafe / Đèn vàng",
                    sceneIcon: "cup.and.saucer.fill",
                    recommendedLUTIDs: ["cafe_portrait_warm", "warm_indoor_tungsten", "korean_studio_soft", "paris_cafe_film", "creamy_milky_skin"],
                    framingTip: framingTip,
                    recommendedFocal: .mm48
                )
            }
            if isFlower {
                return AISceneSuggestion(
                    sceneName: "Chân dung vườn hoa / Nàng thơ",
                    sceneIcon: "camera.macro",
                    recommendedLUTIDs: ["soft_pink_sakura", "dreamy_pastel_muse", "jeju_cream_peach", "japanese_film_girl", "fuji_pro_400h"],
                    framingTip: framingTip,
                    recommendedFocal: .mm77
                )
            }
            if isSkyOrSea {
                return AISceneSuggestion(
                    sceneName: "Chân dung biển & Trời xanh",
                    sceneIcon: "sun.haze.fill",
                    recommendedLUTIDs: ["bronze_sunkissed", "pastel_summer", "nhatrang_sunburst", "okinawa_clear_sea", "japanese_film_girl"],
                    framingTip: framingTip,
                    recommendedFocal: .mm48
                )
            }
            if isNature {
                return AISceneSuggestion(
                    sceneName: "Chân dung ngoại cảnh cây xanh",
                    sceneIcon: "leaf.fill",
                    recommendedLUTIDs: ["japanese_film_girl", "fuji_astia_soft", "mastin_portra_wedding", "dalat_misty", "kodak_portra_160"],
                    framingTip: framingTip,
                    recommendedFocal: .mm77
                )
            }
            if faceCount >= 2 {
                return AISceneSuggestion(
                    sceneName: "Chân dung cặp đôi / Nhóm",
                    sceneIcon: "person.2.fill",
                    recommendedLUTIDs: ["kodak_portra_400", "ethereal_white_wedding", "canon_warm_skin_r5", "fuji_astia_soft", "xiaohongshu_milky"],
                    framingTip: framingTip,
                    recommendedFocal: .mm35
                )
            }
            return AISceneSuggestion(
                sceneName: "Chân dung tôn da",
                sceneIcon: "person.crop.circle.fill",
                recommendedLUTIDs: ["peach_milk_portrait", "porcelain_fair_skin", "seoul_soft_portrait", "korean_studio_soft", "hasselblad_x2d_portrait"],
                framingTip: framingTip,
                recommendedFocal: .mm48
            )
        }

        // 2. PRODUCT / DESK / OBJECTS (Great for tabletop & product shots in Portrait or Photo!)
        if isProductOrDesk {
            return AISceneSuggestion(
                sceneName: "Sản phẩm & Góc bàn",
                sceneIcon: "cube.fill",
                recommendedLUTIDs: ["sony_product_crisp", "minimalist_clean_white", "kinfolk_minimalist", "hasselblad_natural", "leica_contemporary"],
                framingTip: "Dùng 48mm f/2.0 để tách nổi sản phẩm gọn gàng không bị méo góc",
                recommendedFocal: .mm48
            )
        }

        // 3. FOOD & COFFEE
        if isFoodOrCafe {
            return AISceneSuggestion(
                sceneName: "Cafe & Đồ ăn",
                sceneIcon: "cup.and.saucer.fill",
                recommendedLUTIDs: ["food_coffee_pop", "cafe_warm_cozy", "saigon_coffee_morning", "matcha_latte_soft", "paris_cafe_film"],
                framingTip: "Chụp góc 45° hoặc từ trên xuống 90° (Flatlay) với tiêu cự 48mm",
                recommendedFocal: .mm48
            )
        }

        // 4. PETS
        if isPet {
            return AISceneSuggestion(
                sceneName: "Thú cưng đáng yêu",
                sceneIcon: "pawprint.fill",
                recommendedLUTIDs: ["kodak_gold_200", "fuji_reala_ace", "canon_warm_skin_r5", "threads_clean_film", "creamy_milky_skin"],
                framingTip: "Hạ máy ngang tầm mắt thú cưng để tạo góc nhìn sống động",
                recommendedFocal: .mm48
            )
        }

        // 5. FLOWERS & BLOSSOMS
        if isFlower {
            return AISceneSuggestion(
                sceneName: "Hoa & Cận cảnh",
                sceneIcon: "camera.macro",
                recommendedLUTIDs: ["soft_pink_sakura", "pastel_summer", "fuji_velvia_50", "jeju_cream_peach", "y2k_soft_dream"],
                framingTip: "Dùng tiêu cự 48mm–77mm tiến sát để xóa phông cánh hoa mượt mắt",
                recommendedFocal: .mm77
            )
        }

        // 6. NIGHT / NEON STREET
        if isDark || (metrics.avgLuma < 0.34 && metrics.highlightFraction > 0.04) {
            return AISceneSuggestion(
                sceneName: "Phố đêm & Ánh đèn Neon",
                sceneIcon: "moon.stars.fill",
                recommendedLUTIDs: ["cinestill_800t", "hongkong_neon_2046", "cyberpunk_night", "seoul_night_rain", "lowlight_clean_night"],
                framingTip: "Vuốt giảm nhẹ -0.4 EV để biển hiệu & đèn xe không bị cháy trắng",
                recommendedFocal: .mm24
            )
        }

        // 7. SUNSET / GOLDEN HOUR
        if isSunset {
            return AISceneSuggestion(
                sceneName: "Hoàng hôn & Nắng chiều",
                sceneIcon: "sunset.fill",
                recommendedLUTIDs: ["golden_hour", "bali_sunset_glow", "anamorphic_sunset", "hanoi_autumn", "hoian_golden_lantern"],
                framingTip: "Đặt đường chân trời ở vạch 1/3 dưới để lấy trọn sắc mây vàng cam",
                recommendedFocal: .mm24
            )
        }

        // 8. SKY & OCEAN
        if isSkyOrSea {
            return AISceneSuggestion(
                sceneName: "Trời xanh & Biển đảo",
                sceneIcon: "cloud.sun.fill",
                recommendedLUTIDs: ["okinawa_clear_sea", "tokyo_airy", "phuquoc_turquoise", "danang_coastal_blue", "fuji_velvia_50"],
                framingTip: "Căn thước chân trời thật thẳng, dùng 13mm–24mm lấy trọn mây biển",
                recommendedFocal: .mm24
            )
        }

        // 9. NATURE / FOREST / MOUNTAINS
        if isNature {
            return AISceneSuggestion(
                sceneName: "Rừng núi & Thiên nhiên",
                sceneIcon: "leaf.fill",
                recommendedLUTIDs: ["dalat_misty", "kyoto_matcha", "hagiang_epic_green", "sapa_cloud_mist", "moody_forest"],
                framingTip: "Đặt cành lá mờ ở tiền cảnh để ảnh có chiều sâu như máy ảnh ống rời",
                recommendedFocal: .mm35
            )
        }

        // 10. STREET & ARCHITECTURE
        if isCityStreet {
            return AISceneSuggestion(
                sceneName: "Đường phố & Kiến trúc",
                sceneIcon: "building.2.fill",
                recommendedLUTIDs: ["fuji_classic_chrome", "ricoh_gr_positive", "leica_look_m11", "fuji_classic_neg", "architectural_steel"],
                framingTip: "Căn đường thẳng kiến trúc song song lưới 3×3, tiêu cự 28mm–35mm",
                recommendedFocal: .mm35
            )
        }

        // 11. WARM INDOOR LIFESTYLE
        if isWarmIndoor {
            return AISceneSuggestion(
                sceneName: "Không gian ấm áp trong nhà",
                sceneIcon: "lamp.desk.fill",
                recommendedLUTIDs: ["cafe_warm_cozy", "kinfolk_minimalist", "kodak_portra_800", "fuji_nostalgic_neg", "dark_academia"],
                framingTip: "Tận dụng ánh sáng hắt từ cửa sổ hoặc đèn vàng làm điểm nhấn",
                recommendedFocal: .mm35
            )
        }

        // 12. GENERAL EVERYDAY
        return AISceneSuggestion(
            sceneName: isPortraitMode ? "Chân dung vật thể" : "Đời thường sắc nét",
            sceneIcon: "sparkles",
            recommendedLUTIDs: ["fuji_reala_ace", "leica_chrome", "kodak_gold_200", "apple_style_amber", "threads_clean_film"],
            framingTip: "Đặt chủ thể ở 1 trong 4 giao điểm lưới 3×3 để ảnh hài hòa",
            recommendedFocal: .mm28
        )
    }

    private static func computePortraitFramingTip(faceRect: CGRect?, faceCount: Int) -> String {
        guard let box = faceRect else {
            return "Đưa chủ thể vào vùng trung tâm hoặc 1/3 trên để xóa phông sắc nét"
        }
        if box.maxY > 0.94 {
            return "Hạ nhẹ máy xuống cho thoáng đỉnh đầu nhé!"
        }
        if box.width > 0.52 {
            return "Lùi nhẹ 1 bước để khuôn mặt thon gọn & xóa phông sâu hơn"
        }
        if box.midY < 0.40 {
            return "Đưa khuôn mặt cao lên ngang vạch 1/3 trên"
        }
        if box.midX < 0.20 || box.midX > 0.80 {
            return "Kéo chủ thể gần trục 1/3 khung hình"
        }
        return faceCount > 1
            ? "Bố cục nhóm chuẩn đẹp — Bấm chụp ngay! ✓"
            : "Góc mặt chuẩn chân dung — Bấm chụp ngay! ✓"
    }

    // MARK: - Fast Multi-Channel Color Metrics Sampler (Zero GPU Allocation)

    private func sampleColorMetrics(_ pixelBuffer: CVPixelBuffer) -> FrameColorMetrics {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            return FrameColorMetrics(avgLuma: 0.5, topLuma: 0.5, warmth: 0, greenDominance: 0, topBlueRatio: 0, highlightFraction: 0)
        }

        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bpr = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        var sumLuma = 0.0
        var topLumaSum = 0.0
        var topCount = 0.0
        var sumWarmth = 0.0
        var sumGreenDom = 0.0
        var topBlueSum = 0.0
        var highCount = 0.0
        var total = 0.0

        let stepY = max(1, height / 16)
        let stepX = max(1, width / 16)
        let topThresholdY = height / 3

        for y in stride(from: 0, to: height, by: stepY) {
            let row = ptr + y * bpr
            let isTop = y < topThresholdY
            for x in stride(from: 0, to: width, by: stepX) {
                let offset = x * 4 // 32BGRA
                let b = Double(row[offset]) / 255.0
                let g = Double(row[offset + 1]) / 255.0
                let r = Double(row[offset + 2]) / 255.0
                let luma = 0.299 * r + 0.587 * g + 0.114 * b

                sumLuma += luma
                sumWarmth += (r - b)
                sumGreenDom += max(0.0, g - max(r, b))
                if luma > 0.90 { highCount += 1 }
                if isTop {
                    topLumaSum += luma
                    topBlueSum += max(0.0, b - max(r, g * 0.95))
                    topCount += 1
                }
                total += 1
            }
        }

        guard total > 0 else {
            return FrameColorMetrics(avgLuma: 0.5, topLuma: 0.5, warmth: 0, greenDominance: 0, topBlueRatio: 0, highlightFraction: 0)
        }

        return FrameColorMetrics(
            avgLuma: sumLuma / total,
            topLuma: topCount > 0 ? topLumaSum / topCount : sumLuma / total,
            warmth: sumWarmth / total,
            greenDominance: sumGreenDom / total,
            topBlueRatio: topCount > 0 ? topBlueSum / topCount : 0,
            highlightFraction: highCount / total
        )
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
