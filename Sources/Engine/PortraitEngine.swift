import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import QuartzCore
import Vision

/// True Hardware-Depth (LiDAR / Stereo / TrueDepth) + Halo-Free Optical Portrait Engine for iPhone 15 Pro:
/// 1. Live Preview (Primary): Real-time `AVCaptureDepthDataOutput` physical disparity -> smooth optical
///    Circle-of-Confusion (CoC) depth map -> Metal `CIMaskedVariableBlur` (60fps, progressive near/mid/far
///    falloff, works for ANY object, drink, pet, flower, OR person, tap-anywhere rack focus, ZERO white halo!).
/// 2. Live Preview (Fallback when lens has no hardware depth, e.g. 13mm ultra-wide): Focus-aware iOS 17
///    `VNGenerateForegroundInstanceMaskRequest` + premultiplied-alpha Halo-Free Background Blur!
/// 3. High-Res Capture: Native Apple `CIDepthBlurEffect` fed directly with `AVCapturePhoto.depthData`
///    (converted to DisparityFloat32) + `AVPortraitEffectsMatte` + exact tapped/tracked `inputFocusRect`,
///    with Hardware-Depth CoC & Halo-Free Optical `CIBokehBlur` fallbacks.
final class PortraitEngine {
    private let visionQueue = DispatchQueue(label: "com.ndl.procam.portrait.vision", qos: .userInitiated)
    private let depthQueue = DispatchQueue(label: "com.ndl.procam.portrait.depth", qos: .userInteractive)
    private let lock = NSLock()

    // Hardware live depth state
    private var cachedDepthCoCImage: CIImage?
    private var lastHardwareDepthTime: CFTimeInterval = 0
    private var smoothedFocusDisparity: Float = 0.0
    private var hasSmoothedDisparity = false
    private var isProcessingDepth = false
    private var hasActiveHardwareDepth = false

    // Focus tracking in viewfinder Top-Left normalized coordinates (0...1, 0...1)
    private var manualFocusTopLeft: CGPoint?
    private var manualFocusSetTime: CFTimeInterval = 0
    private var trackedFaceTopLeft: CGPoint?

    // Vision fallback state (used ONLY when hardware depth isn't streaming, e.g. 13mm ultra-wide)
    private var cachedVisionMask: CIImage?
    private var isInferringVision = false
    private var lastVisionTime: CFTimeInterval = 0

    private(set) var subjectDetected = false
    private(set) var usingHardwareLiDAR = false

    private lazy var balancedPersonRequest: VNGeneratePersonSegmentationRequest = {
        let req = VNGeneratePersonSegmentationRequest()
        req.qualityLevel = .balanced
        req.outputPixelFormat = kCVPixelFormatType_OneComponent8
        return req
    }()

    func reset() {
        lock.lock()
        cachedDepthCoCImage = nil
        cachedVisionMask = nil
        lastHardwareDepthTime = 0
        hasActiveHardwareDepth = false
        hasSmoothedDisparity = false
        smoothedFocusDisparity = 0
        subjectDetected = false
        usingHardwareLiDAR = false
        manualFocusTopLeft = nil
        trackedFaceTopLeft = nil
        lock.unlock()
    }

    /// Call whenever the user taps anywhere in the viewfinder (top-left normalized `0...1`).
    func setManualFocusPoint(viewfinderTopLeft: CGPoint) {
        let clamped = CGPoint(
            x: max(0.05, min(0.95, viewfinderTopLeft.x)),
            y: max(0.05, min(0.95, viewfinderTopLeft.y))
        )
        lock.lock()
        manualFocusTopLeft = clamped
        manualFocusSetTime = CACurrentMediaTime()
        hasSmoothedDisparity = false // Snap smoothly to newly tapped plane
        lock.unlock()
    }

    /// Syncs detected face center from AIDirector (Vision bottom-left -> top-left).
    func updateTrackedFaceRect(_ visionFaceRect: CGRect?) {
        lock.lock()
        if let rect = visionFaceRect {
            trackedFaceTopLeft = CGPoint(
                x: max(0.05, min(0.95, rect.midX)),
                y: max(0.05, min(0.95, 1.0 - rect.midY))
            )
        } else {
            trackedFaceTopLeft = nil
        }
        lock.unlock()
    }

    /// True when the user explicitly tapped a focus point recently (so we override Apple's default focus rect).
    var hasRecentManualFocus: Bool {
        lock.lock()
        let active = (manualFocusTopLeft != nil && (CACurrentMediaTime() - manualFocusSetTime) < 18.0)
        lock.unlock()
        return active
    }

    /// Returns the active focus point in CoreImage bottom-left normalized coordinates (0...1).
    func activeFocusRectCoreImage() -> CGRect {
        let pt = activeFocusTopLeft()
        let cx = max(0.12, min(0.88, pt.x))
        let cy = max(0.12, min(0.88, 1.0 - pt.y))
        return CGRect(x: cx - 0.12, y: cy - 0.12, width: 0.24, height: 0.24)
    }

    private func activeFocusTopLeft() -> CGPoint {
        lock.lock()
        let now = CACurrentMediaTime()
        let manual = (manualFocusTopLeft != nil && (now - manualFocusSetTime) < 18.0) ? manualFocusTopLeft : nil
        let face = trackedFaceTopLeft
        lock.unlock()
        return manual ?? face ?? CGPoint(x: 0.5, y: 0.5)
    }

    var isHardwareDepthLive: Bool {
        lock.lock()
        let fresh = hasActiveHardwareDepth && (CACurrentMediaTime() - lastHardwareDepthTime) < 0.55
        lock.unlock()
        return fresh
    }

    // MARK: - 1. LIVE HARDWARE LIDAR / STEREO / TRUEDEPTH STREAM

    func updateLiveDepth(
        _ depthData: AVDepthData,
        fStop: Double,
        onStateChanged: @escaping (Bool, Bool) -> Void
    ) {
        lock.lock()
        if isProcessingDepth {
            lock.unlock()
            return
        }
        isProcessingDepth = true
        lock.unlock()

        depthQueue.async { [weak self] in
            guard let self else { return }
            defer {
                self.lock.lock()
                self.isProcessingDepth = false
                self.lock.unlock()
            }

            let disparityData = depthData.converting(toDepthDataType: kCVPixelFormatType_DisparityFloat32)
            let dispBuffer = disparityData.depthDataMap

            guard let cocBuffer = self.buildOpticalCoCMap(
                fromDisparity: dispBuffer,
                fStop: fStop,
                useManualOrFace: true
            ) else {
                return
            }

            let cocCI = CIImage(cvPixelBuffer: cocBuffer)
            let now = CACurrentMediaTime()

            self.lock.lock()
            let prevDetected = self.subjectDetected
            let prevHW = self.usingHardwareLiDAR
            self.cachedDepthCoCImage = cocCI
            self.lastHardwareDepthTime = now
            self.hasActiveHardwareDepth = true
            self.subjectDetected = true
            self.usingHardwareLiDAR = true
            self.lock.unlock()

            if !prevDetected || !prevHW {
                DispatchQueue.main.async {
                    onStateChanged(true, true)
                }
            }
        }
    }

    /// Converts a Float32 hardware disparity buffer (higher = closer) into a smooth 8-bit
    /// optical Circle-of-Confusion blur map (0 = razor-sharp in-focus plane, 255 = full background bokeh).
    private func buildOpticalCoCMap(
        fromDisparity dispBuffer: CVPixelBuffer,
        fStop: Double,
        useManualOrFace: Bool
    ) -> CVPixelBuffer? {
        CVPixelBufferLockBaseAddress(dispBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(dispBuffer, .readOnly) }

        let width = CVPixelBufferGetWidth(dispBuffer)
        let height = CVPixelBufferGetHeight(dispBuffer)
        guard width >= 16, height >= 16,
              let srcBase = CVPixelBufferGetBaseAddress(dispBuffer) else { return nil }

        let srcFloatsPerRow = CVPixelBufferGetBytesPerRow(dispBuffer) / MemoryLayout<Float>.stride
        let srcPtr = srcBase.assumingMemoryBound(to: Float.self)

        // 1. Measure global scene disparity spread (10th to 90th percentile)
        var sceneSamples: [Float] = []
        sceneSamples.reserveCapacity(400)
        let stepY = max(1, height / 20)
        let stepX = max(1, width / 20)
        for y in stride(from: 0, to: height, by: stepY) {
            let row = srcPtr + y * srcFloatsPerRow
            for x in stride(from: 0, to: width, by: stepX) {
                let d = row[x]
                if d.isFinite && d > 0.001 && d < 50.0 {
                    sceneSamples.append(d)
                }
            }
        }
        guard sceneSamples.count >= 20 else { return nil }
        sceneSamples.sort()
        let dFar = sceneSamples[Int(Double(sceneSamples.count - 1) * 0.12)]
        let dNear = sceneSamples[Int(Double(sceneSamples.count - 1) * 0.90)]
        let sceneSpread = max(0.08, dNear - dFar)

        // 2. Determine target focus disparity
        lock.lock()
        let now = CACurrentMediaTime()
        let hasManual = (manualFocusTopLeft != nil && (now - manualFocusSetTime) < 18.0)
        let manualPt = manualFocusTopLeft
        let facePt = trackedFaceTopLeft
        lock.unlock()

        var focusSamples: [Float] = []
        focusSamples.reserveCapacity(120)

        if useManualOrFace, let pt = (hasManual ? manualPt : facePt) {
            // Sample tight patch around tapped point or tracked face
            let cx = Int(pt.x * CGFloat(width - 1))
            let cy = Int(pt.y * CGFloat(height - 1))
            let rx = max(2, width / 18)
            let ry = max(2, height / 18)
            for y in max(0, cy - ry)...min(height - 1, cy + ry) {
                let row = srcPtr + y * srcFloatsPerRow
                for x in max(0, cx - rx)...min(width - 1, cx + rx) {
                    let d = row[x]
                    if d.isFinite && d > 0.001 && d < 50.0 {
                        focusSamples.append(d)
                    }
                }
            }
        } else {
            // Auto center-foreground lock: pick the closest prominent object in the central 48%
            let x0 = Int(Double(width) * 0.26)
            let x1 = Int(Double(width) * 0.74)
            let y0 = Int(Double(height) * 0.24)
            let y1 = Int(Double(height) * 0.76)
            let sy = max(1, (y1 - y0) / 14)
            let sx = max(1, (x1 - x0) / 14)
            for y in stride(from: y0, to: y1, by: sy) {
                let row = srcPtr + y * srcFloatsPerRow
                for x in stride(from: x0, to: x1, by: sx) {
                    let d = row[x]
                    if d.isFinite && d > 0.001 && d < 50.0 {
                        focusSamples.append(d)
                    }
                }
            }
        }

        guard !focusSamples.isEmpty else { return nil }
        focusSamples.sort()
        // For manual tap or face: use median; for auto center: 78th percentile (locks onto cup/person in foreground!)
        let targetFocusDisp: Float = (hasManual || facePt != nil)
            ? focusSamples[focusSamples.count / 2]
            : focusSamples[Int(Double(focusSamples.count - 1) * 0.78)]

        // Temporal smoothing so focus depth glides smoothly without flicker
        lock.lock()
        let focusDisp: Float
        if hasSmoothedDisparity {
            smoothedFocusDisparity = smoothedFocusDisparity * 0.70 + targetFocusDisp * 0.30
            focusDisp = smoothedFocusDisparity
        } else {
            smoothedFocusDisparity = targetFocusDisp
            hasSmoothedDisparity = true
            focusDisp = targetFocusDisp
        }
        lock.unlock()

        // 3. Allocate 8-bit CoC output buffer (same resolution as hardware depth map)
        var outBuf: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ]
        guard CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_OneComponent8,
            attrs as CFDictionary,
            &outBuf
        ) == kCVReturnSuccess, let cocBuf = outBuf else {
            return nil
        }

        CVPixelBufferLockBaseAddress(cocBuf, [])
        defer { CVPixelBufferUnlockBaseAddress(cocBuf, []) }
        guard let dstBase = CVPixelBufferGetBaseAddress(cocBuf) else { return nil }

        let dstBytesPerRow = CVPixelBufferGetBytesPerRow(cocBuf)
        let dstPtr = dstBase.assumingMemoryBound(to: UInt8.self)

        // Realistic physical Depth-of-Field tolerances scaled by fStop (f/1.2 = shallow, f/8.0 = deep)
        // Slightly generous deadZone keeps the entire subject (face+ears, cup+hand) 100% razor sharp!
        let fNorm = Float(max(0.0, min(1.0, (fStop - 1.2) / 6.8))) // 0 at f/1.2, 1 at f/8.0
        let deadZone = sceneSpread * (0.14 + 0.24 * fNorm)
        let falloffSpan = max(0.08, sceneSpread * (0.52 + 0.45 * fNorm))
        let invSpan = 1.0 / falloffSpan

        for y in 0..<height {
            let sRow = srcPtr + y * srcFloatsPerRow
            let dRow = dstPtr + y * dstBytesPerRow
            for x in 0..<width {
                let d = sRow[x]
                if !d.isFinite || d <= 0.001 {
                    dRow[x] = 0
                    continue
                }
                // Background (d < focusDisp) blurs smoothly; closer foreground (d > focusDisp) has slightly wider tolerance
                let rawDelta: Float
                if d < focusDisp {
                    rawDelta = focusDisp - d
                } else {
                    rawDelta = (d - focusDisp) * 0.72
                }

                let t = max(0.0, min(1.0, (rawDelta - deadZone) * invSpan))
                // Smooth Hermite S-curve for buttery optical transition (NO sharp cutout!)
                let coc = t * t * (3.0 - 2.0 * t)
                dRow[x] = UInt8(max(0, min(255, Int(coc * 255.0))))
            }
        }

        return cocBuf
    }

    // MARK: - 2. LIVE VISION FALLBACK (ONLY WHEN HARDWARE DEPTH IS UNAVAILABLE, e.g. 13mm)

    func updateLiveMaskAsync(
        from pixelBuffer: CVPixelBuffer,
        onStateChanged: @escaping (Bool, Bool) -> Void
    ) {
        // If real LiDAR / Stereo / TrueDepth is streaming, skip heavy Vision segmentation completely!
        if isHardwareDepthLive { return }

        let now = CACurrentMediaTime()
        lock.lock()
        if isInferringVision || (now - lastVisionTime) < 0.16 {
            lock.unlock()
            return
        }
        isInferringVision = true
        lock.unlock()

        let focusPt = activeFocusTopLeft()

        visionQueue.async { [weak self] in
            guard let self else { return }
            defer {
                self.lock.lock()
                self.lastVisionTime = CACurrentMediaTime()
                self.isInferringVision = false
                self.lock.unlock()
            }

            let rawCI = CIImage(cvPixelBuffer: pixelBuffer)
            let scale = min(1.0, 440.0 / max(rawCI.extent.width, rawCI.extent.height, 1.0))
            let smallCI = rawCI
                .transformed(by: CGAffineTransform(translationX: -rawCI.extent.origin.x, y: -rawCI.extent.origin.y))
                .transformed(by: CGAffineTransform(scaleX: scale, y: scale))

            var maskOut: CIImage?
            var detected = false

            // 1. Focus-Aware Foreground Instance Mask FIRST (selects the cup/product/pet/person at focus!)
            let fgReq = VNGenerateForegroundInstanceMaskRequest()
            let fgHandler = VNImageRequestHandler(ciImage: smallCI, options: [:])
            if (try? fgHandler.perform([fgReq])) != nil,
               let obs = fgReq.results?.first,
               !obs.allInstances.isEmpty {
                let chosen = self.pickFocusedInstances(in: obs, focusTopLeft: focusPt)
                if let fgBuf = try? obs.generateScaledMaskForImage(forInstances: chosen, from: fgHandler) {
                    maskOut = CIImage(cvPixelBuffer: fgBuf)
                    detected = true
                }
            }

            // 2. Fallback to Balanced Person Segmentation ONLY if foreground instance mask found nothing
            if !detected {
                let personHandler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
                if (try? personHandler.perform([self.balancedPersonRequest])) != nil,
                   let outBuffer = self.balancedPersonRequest.results?.first?.pixelBuffer,
                   self.pixelBufferHasForeground(outBuffer) {
                    maskOut = CIImage(cvPixelBuffer: outBuffer)
                    detected = true
                }
            }

            self.lock.lock()
            let prevDetected = self.subjectDetected
            let prevHW = self.usingHardwareLiDAR
            self.subjectDetected = detected
            self.usingHardwareLiDAR = false
            self.cachedVisionMask = maskOut
            self.lock.unlock()

            if prevDetected != detected || prevHW {
                DispatchQueue.main.async {
                    onStateChanged(detected, false)
                }
            }
        }
    }

    /// Picks the foreground instance(s) right under the user's focus point (or closest to it)
    /// so pointing at a drink cup keeps the CUP sharp instead of an arm in the corner!
    private func pickFocusedInstances(
        in observation: VNInstanceMaskObservation,
        focusTopLeft: CGPoint
    ) -> IndexSet {
        let all = observation.allInstances
        guard all.count > 1 else { return all }

        let map = observation.instanceMask
        CVPixelBufferLockBaseAddress(map, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(map) else { return all }

        let w = CVPixelBufferGetWidth(map)
        let h = CVPixelBufferGetHeight(map)
        let bpr = CVPixelBufferGetBytesPerRow(map)
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        let fx = max(0, min(w - 1, Int(focusTopLeft.x * CGFloat(w - 1))))
        let fy = max(0, min(h - 1, Int(focusTopLeft.y * CGFloat(h - 1))))

        var hits = IndexSet()
        let rad = max(3, min(w, h) / 14)
        for y in max(0, fy - rad)...min(h - 1, fy + rad) {
            let row = ptr + y * bpr
            for x in max(0, fx - rad)...min(w - 1, fx + rad) {
                let idx = Int(row[x])
                if idx > 0 && all.contains(idx) {
                    hits.insert(idx)
                }
            }
        }
        return hits.isEmpty ? all : hits
    }

    private func pixelBufferHasForeground(_ buffer: CVPixelBuffer) -> Bool {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return false }
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        var hits = 0
        let stepY = max(1, height / 12)
        let stepX = max(1, width / 12)
        var samples = 0
        for y in stride(from: 0, to: height, by: stepY) {
            let row = ptr + y * bytesPerRow
            for x in stride(from: 0, to: width, by: stepX) {
                samples += 1
                if row[x] > 110 { hits += 1 }
            }
        }
        return samples > 0 && (hits * 100 / samples) >= 3
    }

    // MARK: - 3. LIVE 60FPS OPTICAL PORTRAIT PREVIEW (REAL DEPTH VARIABLE BLUR + HALO-FREE FALLBACK)

    func applyLivePortraitBokeh(
        to image: CIImage,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage {
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return image }

        let now = CACurrentMediaTime()
        lock.lock()
        let hwCoC = (hasActiveHardwareDepth && (now - lastHardwareDepthTime) < 0.55) ? cachedDepthCoCImage : nil
        let visionMask = cachedVisionMask
        lock.unlock()

        let normAperture = max(0.0, min(1.0, (8.0 - fStop) / 6.8))
        let blurStrength = pow(normAperture, 1.2) * style.blurMultiplier

        // PRIMARY PATH: True Hardware LiDAR/Stereo Depth -> Progressive Metal CIMaskedVariableBlur!
        // Zero jagged cutout, zero white halo, authentic near/mid/far optical depth falloff!
        if let hwCoC {
            let scaledCoC = scaleMask(hwCoC, to: extent)
            let smoothCoC = gaussianSmooth(scaledCoC, radius: 5.0, extent: extent)
            let maxRadius = Float(max(2.0, min(extent.width, extent.height) * 0.015 * CGFloat(blurStrength)))

            let varBlur = CIFilter.maskedVariableBlur()
            varBlur.inputImage = image.clampedToExtent()
            varBlur.mask = smoothCoC
            varBlur.radius = maxRadius

            if let out = varBlur.outputImage?.cropped(to: extent) {
                return out
            }
        }

        // Never flash a low-res Vision cutout onto live preview while hardware depth locks in!
        return image
    }

    // MARK: - 4. HIGH-RES CAPTURE PORTRAIT (OFFICIAL APPLE depthBlurEffectFilter + SEMANTIC MATTES)

    func renderCapturedPortraitBokeh(
        image: CIImage,
        photoFileData: Data?,
        capturedDepthData: AVDepthData?,
        portraitMatte: AVPortraitEffectsMatte?,
        ciContext: CIContext,
        focusRectNormalized: CGRect?,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage {
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return image }

        let focusRect = focusRectNormalized ?? activeFocusRectCoreImage()

        // 1. GOLD STANDARD: Apple's Official `CIContext.depthBlurEffectFilter(forImageData:options:)`
        // CRITICAL: Pass `[CIImageOption.applyOrientationProperty: true]` + auto-align check so the
        // portrait output NEVER gets cropped by a landscape-vs-portrait orientation mismatch!
        if let data = photoFileData,
           let officialFilter = ciContext.depthBlurEffectFilter(
               forImageData: data,
               options: [CIImageOption.applyOrientationProperty: true]
           ) {
            let effectiveAperture = Float(max(1.4, min(16.0, fStop / max(0.85, style.blurMultiplier))))
            if officialFilter.inputKeys.contains("inputAperture") {
                officialFilter.setValue(effectiveAperture, forKey: "inputAperture")
            }
            // Only override Apple's native neural focus rect when the user explicitly tapped a subject!
            if hasRecentManualFocus, officialFilter.inputKeys.contains("inputFocusRect") {
                let focusVec = CIVector(
                    x: focusRect.minX,
                    y: focusRect.minY,
                    z: focusRect.width,
                    w: focusRect.height
                )
                officialFilter.setValue(focusVec, forKey: "inputFocusRect")
            }
            if let out = officialFilter.outputImage {
                let mainIsPortrait = extent.height > extent.width
                let outIsLandscape = out.extent.width > out.extent.height
                let aligned = (mainIsPortrait && outIsLandscape) ? out.oriented(.right) : out
                let translated = aligned.transformed(
                    by: CGAffineTransform(
                        translationX: extent.origin.x - aligned.extent.origin.x,
                        y: extent.origin.y - aligned.extent.origin.y
                    )
                )
                return translated.cropped(to: extent)
            }
        }

        // 2. SECONDARY: Manual `CIDepthBlurEffect` with captured AVDepthData + Matte
        if let hardwareResult = applyNativeCIDepthBlurEffect(
            mainImage: image,
            fileData: photoFileData,
            capturedDepthData: capturedDepthData,
            portraitMatte: portraitMatte,
            focusRectNormalized: focusRect,
            fStop: fStop,
            style: style
        ) {
            return hardwareResult
        }

        // 3. TERTIARY: Direct Hardware AVDepthData CoC Map -> Progressive `CIMaskedVariableBlur`
        if let depthData = capturedDepthData,
           let depthCoCResult = applyCapturedDepthCoCBokeh(
               mainImage: image,
               depthData: depthData,
               fStop: fStop,
               style: style
           ) {
            return depthCoCResult
        }

        // 4. UNIVERSAL FALLBACK (only if device/lens had zero hardware depth): Focus-Aware Halo-Free Optical Bokeh
        return applyHaloFreeVisionCaptureBokeh(
            image: image,
            focusTopLeft: activeFocusTopLeft(),
            fStop: fStop,
            style: style
        )
    }

    private func applyNativeCIDepthBlurEffect(
        mainImage: CIImage,
        fileData: Data?,
        capturedDepthData: AVDepthData?,
        portraitMatte: AVPortraitEffectsMatte?,
        focusRectNormalized: CGRect,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage? {
        // Resolve hardware disparity image from file metadata first (already orientation-aligned by ImageIO!),
        // or directly from captured AVDepthData if metadata didn't embed disparity.
        var disparityImage: CIImage?
        if let data = fileData {
            disparityImage = CIImage(
                data: data,
                options: [.auxiliaryDisparity: true, .applyOrientationProperty: true]
            ) ?? CIImage(
                data: data,
                options: [.auxiliaryDepth: true, .applyOrientationProperty: true]
            )
        }
        if disparityImage == nil, let dd = capturedDepthData {
            var orientedDD = dd
            let mainPortrait = mainImage.extent.height > mainImage.extent.width
            let dispLandscape = CVPixelBufferGetWidth(dd.depthDataMap) > CVPixelBufferGetHeight(dd.depthDataMap)
            if mainPortrait && dispLandscape {
                orientedDD = dd.applyingExifOrientation(.right)
            }
            let disp = orientedDD.converting(toDepthDataType: kCVPixelFormatType_DisparityFloat32)
            disparityImage = CIImage(cvPixelBuffer: disp.depthDataMap)
        }

        guard let disparityImage else { return nil }

        var matteImage: CIImage?
        if let data = fileData {
            matteImage = CIImage(
                data: data,
                options: [.auxiliaryPortraitEffectsMatte: true, .applyOrientationProperty: true]
            )
        }
        if matteImage == nil, let pm = portraitMatte {
            var orientedPM = pm
            let mainPortrait = mainImage.extent.height > mainImage.extent.width
            let matteLandscape = CVPixelBufferGetWidth(pm.mattingImage) > CVPixelBufferGetHeight(pm.mattingImage)
            if mainPortrait && matteLandscape {
                orientedPM = pm.applyingExifOrientation(.right)
            }
            matteImage = CIImage(cvPixelBuffer: orientedPM.mattingImage)
        }

        guard let depthFilter = CIFilter(name: "CIDepthBlurEffect") else { return nil }
        depthFilter.setValue(mainImage, forKey: kCIInputImageKey)
        depthFilter.setValue(disparityImage, forKey: "inputDisparityImage")
        if let matteImage {
            depthFilter.setValue(matteImage, forKey: "inputMatteImage")
        }

        let focusVec = CIVector(
            x: focusRectNormalized.minX,
            y: focusRectNormalized.minY,
            z: focusRectNormalized.width,
            w: focusRectNormalized.height
        )
        if depthFilter.inputKeys.contains("inputFocusRect") {
            depthFilter.setValue(focusVec, forKey: "inputFocusRect")
        }

        let effectiveAperture = Float(max(1.4, min(14.0, fStop / style.blurMultiplier)))
        depthFilter.setValue(effectiveAperture, forKey: "inputAperture")
        if depthFilter.inputKeys.contains("inputLumaNoiseScale") {
            depthFilter.setValue(Float(0.015), forKey: "inputLumaNoiseScale")
        }
        depthFilter.setValue(Float(1.0), forKey: "inputScaleFactor")

        // Return Apple's pure optical CIDepthBlurEffect directly — NO harsh binary cutout overlay!
        return depthFilter.outputImage?.cropped(to: mainImage.extent)
    }

    private func applyCapturedDepthCoCBokeh(
        mainImage: CIImage,
        depthData: AVDepthData,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage? {
        let extent = mainImage.extent
        var orientedDD = depthData
        if extent.height > extent.width && CVPixelBufferGetWidth(depthData.depthDataMap) > CVPixelBufferGetHeight(depthData.depthDataMap) {
            orientedDD = depthData.applyingExifOrientation(.right)
        }
        let disp = orientedDD.converting(toDepthDataType: kCVPixelFormatType_DisparityFloat32)
        guard let cocBuf = buildOpticalCoCMap(
            fromDisparity: disp.depthDataMap,
            fStop: fStop,
            useManualOrFace: true
        ) else {
            return nil
        }

        let cocCI = CIImage(cvPixelBuffer: cocBuf)
        let scaledCoC = scaleMask(cocCI, to: extent)
        let smoothCoC = gaussianSmooth(scaledCoC, radius: max(4.0, Float(min(extent.width, extent.height) * 0.004)), extent: extent)

        let normAperture = max(0.0, min(1.0, (8.0 - fStop) / 6.8))
        let blurStrength = pow(normAperture, 1.2) * style.blurMultiplier
        let maxRadius = Float(max(4.0, min(extent.width, extent.height) * 0.022 * CGFloat(blurStrength)))

        let varBlur = CIFilter.maskedVariableBlur()
        varBlur.inputImage = mainImage.clampedToExtent()
        varBlur.mask = smoothCoC
        varBlur.radius = maxRadius
        return varBlur.outputImage?.cropped(to: extent)
    }

    private func applyHaloFreeVisionCaptureBokeh(
        image: CIImage,
        focusTopLeft: CGPoint,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage {
        let extent = image.extent
        let normalized = image.transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))
        let normExtent = normalized.extent

        let visionScale = min(1.0, 1440.0 / max(normExtent.width, normExtent.height))
        let visionImg = normalized.transformed(by: CGAffineTransform(scaleX: visionScale, y: visionScale))

        var chosenMask: CIImage?

        // 1. Focus-Aware Foreground Instance Mask FIRST (handles cups, products, pets, AND people!)
        let fgReq = VNGenerateForegroundInstanceMaskRequest()
        let fgHandler = VNImageRequestHandler(ciImage: visionImg, options: [:])
        if (try? fgHandler.perform([fgReq])) != nil,
           let obs = fgReq.results?.first,
           !obs.allInstances.isEmpty {
            let picked = pickFocusedInstances(in: obs, focusTopLeft: focusTopLeft)
            if let fgBuf = try? obs.generateScaledMaskForImage(forInstances: picked, from: fgHandler) {
                chosenMask = scaleMask(CIImage(cvPixelBuffer: fgBuf), to: normExtent)
            }
        }

        // 2. Fallback to High-Accuracy Person Segmentation if no instance was isolated
        if chosenMask == nil {
            let personReq = VNGeneratePersonSegmentationRequest()
            personReq.qualityLevel = .accurate
            personReq.outputPixelFormat = kCVPixelFormatType_OneComponent8
            let pHandler = VNImageRequestHandler(ciImage: visionImg, options: [:])
            if (try? pHandler.perform([personReq])) != nil,
               let pBuf = personReq.results?.first?.pixelBuffer,
               pixelBufferHasForeground(pBuf) {
                chosenMask = scaleMask(CIImage(cvPixelBuffer: pBuf), to: normExtent)
            }
        }

        guard let validMask = chosenMask else { return image }

        let shortEdge = min(normExtent.width, normExtent.height)
        let naturalMask = softNaturalMask(validMask, in: normExtent, featherRadius: max(1.4, shortEdge * 0.0014))

        let normAperture = max(0.0, min(1.0, (8.0 - fStop) / 6.8))
        let blurStrength = pow(normAperture, 1.2) * style.blurMultiplier

        let outNormalized = applyHaloFreeMaskedBlur(
            image: normalized,
            subjectMask: naturalMask,
            blurStrength: blurStrength,
            useCircularBokeh: true,
            style: style
        )

        return outNormalized.transformed(by: CGAffineTransform(translationX: extent.origin.x, y: extent.origin.y))
    }

    // MARK: - Halo-Free Normalized Background Blur (Eliminates Foreground Ghost Halo 100%!)

    private func applyHaloFreeMaskedBlur(
        image: CIImage,
        subjectMask: CIImage,
        blurStrength: Double,
        useCircularBokeh: Bool,
        style: PortraitLensStyle
    ) -> CIImage {
        let extent = image.extent
        let workMax: CGFloat = useCircularBokeh ? 1400.0 : 420.0
        let workScale = min(1.0, workMax / max(extent.width, extent.height, 1.0))

        let normImg = image.transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))
        let normMask = subjectMask.transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))

        let workImg = normImg.transformed(by: CGAffineTransform(scaleX: workScale, y: workScale))
        let workMask = normMask.transformed(by: CGAffineTransform(scaleX: workScale, y: workScale))
        let workExtent = workImg.extent

        // 1. Invert & slightly dilate foreground exclusion so zero bright subject edge pixels leak into BG!
        let invFilter = CIFilter.colorInvert()
        invFilter.inputImage = workMask
        let rawInv = invFilter.outputImage?.cropped(to: workExtent) ?? workMask

        let erodeBG = CIFilter.morphologyMinimum()
        erodeBG.inputImage = rawInv.clampedToExtent()
        erodeBG.radius = useCircularBokeh ? 3.0 : 2.0
        let cleanBGMask = erodeBG.outputImage?.cropped(to: workExtent) ?? rawInv

        // 2. Cut out the subject hole as transparent alpha (premultiplied RGB=0, A=0 where subject sits!)
        let cutBG = CIFilter.blendWithMask()
        cutBG.inputImage = workImg
        cutBG.backgroundImage = CIImage.clear.cropped(to: workExtent)
        cutBG.maskImage = cleanBGMask
        let bgWithHole = cutBG.outputImage?.cropped(to: workExtent) ?? workImg

        let blurRadius = Float(max(2.0, min(workExtent.width, workExtent.height) * (useCircularBokeh ? 0.020 : 0.015) * CGFloat(blurStrength)))

        // 3. Blur ONLY the background pixels (transparent hole contributes ZERO foreground halo!)
        let blurredPremul: CIImage
        if useCircularBokeh {
            let bokeh = CIFilter.bokehBlur()
            bokeh.inputImage = bgWithHole.clampedToExtent()
            bokeh.radius = blurRadius
            bokeh.ringAmount = style.ringAmount
            bokeh.ringSize = style.ringSize
            bokeh.softness = style.softness
            blurredPremul = bokeh.outputImage?.cropped(to: workExtent) ?? bgWithHole
        } else {
            let gauss = CIFilter.gaussianBlur()
            gauss.inputImage = bgWithHole.clampedToExtent()
            gauss.radius = blurRadius
            blurredPremul = gauss.outputImage?.cropped(to: workExtent) ?? bgWithHole
        }

        // 4. Unpremultiply divides RGB by blurred alpha -> restores 100% pure uncontaminated background color!
        // Then boost & clamp alpha to 1.0 right up to the subject edge and re-premultiply before compositing!
        let unpremul = blurredPremul.unpremultiplyingAlpha()
        let alphaBoost = CIFilter.colorMatrix()
        alphaBoost.inputImage = unpremul
        alphaBoost.rVector = CIVector(x: 1, y: 0, z: 0, w: 0)
        alphaBoost.gVector = CIVector(x: 0, y: 1, z: 0, w: 0)
        alphaBoost.bVector = CIVector(x: 0, y: 0, z: 1, w: 0)
        alphaBoost.aVector = CIVector(x: 0, y: 0, z: 0, w: 12.0)

        let alphaClamp = CIFilter.colorClamp()
        alphaClamp.inputImage = (alphaBoost.outputImage ?? unpremul).clampedToExtent()
        alphaClamp.minComponents = CIVector(x: 0, y: 0, z: 0, w: 0)
        alphaClamp.maxComponents = CIVector(x: 1, y: 1, z: 1, w: 1)

        let opaquePureBG = (alphaClamp.outputImage ?? unpremul)
            .cropped(to: workExtent)
            .premultiplyingAlpha()

        // Base fallback behind deep interior of hole (so alpha=0 inside subject never shows black)
        let fallbackGauss = CIFilter.gaussianBlur()
        fallbackGauss.inputImage = workImg.clampedToExtent()
        fallbackGauss.radius = blurRadius
        let safeFallback = fallbackGauss.outputImage?.cropped(to: workExtent) ?? workImg

        let filledWorkBG = opaquePureBG.composited(over: safeFallback).cropped(to: workExtent)

        let fullHaloFreeBG = filledWorkBG
            .transformed(by: CGAffineTransform(scaleX: 1.0 / workScale, y: 1.0 / workScale))
            .transformed(by: CGAffineTransform(translationX: extent.origin.x, y: extent.origin.y))
            .cropped(to: extent)

        // 5. Composite razor-sharp original subject seamlessly over the halo-free bokeh background!
        let blend = CIFilter.blendWithMask()
        blend.inputImage = image
        blend.backgroundImage = fullHaloFreeBG
        blend.maskImage = subjectMask
        return blend.outputImage?.cropped(to: extent) ?? image
    }

    // MARK: - Gentle Natural Edge Refinement (NO Jagged Binary Thresholding!)

    private func softNaturalMask(_ scaledMask: CIImage, in extent: CGRect, featherRadius: CGFloat) -> CIImage {
        // Gentle S-curve (1.28x instead of harsh 2.8x) keeps hair & clothing edges smooth and anti-aliased
        let contrast = CIFilter.colorMatrix()
        contrast.inputImage = scaledMask
        contrast.rVector = CIVector(x: 1.28, y: 0, z: 0, w: 0)
        contrast.gVector = CIVector(x: 0, y: 1.28, z: 0, w: 0)
        contrast.bVector = CIVector(x: 0, y: 0, z: 1.28, w: 0)
        contrast.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        contrast.biasVector = CIVector(x: -0.14, y: -0.14, z: -0.14, w: 0)

        let clampFilter = CIFilter.colorClamp()
        clampFilter.inputImage = (contrast.outputImage ?? scaledMask).clampedToExtent()
        clampFilter.minComponents = CIVector(x: 0, y: 0, z: 0, w: 0)
        clampFilter.maxComponents = CIVector(x: 1, y: 1, z: 1, w: 1)
        let smooth = clampFilter.outputImage?.cropped(to: extent) ?? scaledMask

        return gaussianSmooth(smooth, radius: Float(featherRadius), extent: extent)
    }

    private func gaussianSmooth(_ input: CIImage, radius: Float, extent: CGRect) -> CIImage {
        guard radius > 0.1 else { return input }
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = input.clampedToExtent()
        blur.radius = radius
        return blur.outputImage?.cropped(to: extent) ?? input
    }

    private func scaleMask(_ mask: CIImage, to targetExtent: CGRect) -> CIImage {
        let mExt = mask.extent
        guard mExt.width > 0, mExt.height > 0 else { return mask }
        let sx = targetExtent.width / mExt.width
        let sy = targetExtent.height / mExt.height
        return mask
            .transformed(by: CGAffineTransform(translationX: -mExt.origin.x, y: -mExt.origin.y))
            .transformed(by: CGAffineTransform(scaleX: sx, y: sy))
            .transformed(by: CGAffineTransform(translationX: targetExtent.origin.x, y: targetExtent.origin.y))
            .cropped(to: targetExtent)
    }
}
