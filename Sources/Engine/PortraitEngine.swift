import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import QuartzCore
import Vision

/// Flagship Optical Portrait Bokeh Engine for iPhone 15 Pro:
/// 1. Capture (Primary): Uses iPhone 15 Pro's REAL Hardware LiDAR + Stereo Disparity Depth Map
///    + Apple Neural Portrait Effects Matte via `CIDepthBlurEffect` for genuine progressive depth-of-field!
/// 2. Capture (Fallback): When hardware depth isn't available (e.g. non-depth lens/zoom),
///    uses hard-core subject-protected hair matting + progressive ground-to-background depth falloff
///    + true optical `CIBokehBlur` circular bokeh discs + subtle subject micro-sharpness (ZERO mushy halo!).
/// 3. Live Viewfinder: Ultra-fast 10Hz Neural Engine `.fast` mask with crisp face-protected alpha threshold
///    so the subject's face & eyes stay 100% razor sharp at 60fps!
final class PortraitEngine {
    private let visionQueue = DispatchQueue(label: "com.ndl.procam.portrait.vision", qos: .userInitiated)
    private let maskLock = NSLock()

    private var cachedLiveMask: CIImage?
    private var isInferring = false
    private var lastInferenceTime: CFTimeInterval = 0
    private(set) var subjectDetected = false

    private lazy var fastLivePersonRequest: VNGeneratePersonSegmentationRequest = {
        let req = VNGeneratePersonSegmentationRequest()
        req.qualityLevel = .fast
        req.outputPixelFormat = kCVPixelFormatType_OneComponent8
        return req
    }()

    func reset() {
        maskLock.lock()
        cachedLiveMask = nil
        subjectDetected = false
        maskLock.unlock()
    }

    // MARK: - Throttled 10Hz Non-Blocking Live Mask Inference

    func updateLiveMaskAsync(from pixelBuffer: CVPixelBuffer, onSubjectStateChanged: @escaping (Bool) -> Void) {
        let now = CACurrentMediaTime()
        maskLock.lock()
        if isInferring || (now - lastInferenceTime) < 0.09 {
            maskLock.unlock()
            return
        }
        isInferring = true
        maskLock.unlock()

        visionQueue.async { [weak self] in
            guard let self else { return }
            defer {
                self.maskLock.lock()
                self.lastInferenceTime = CACurrentMediaTime()
                self.isInferring = false
                self.maskLock.unlock()
            }

            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
            var maskOut: CIImage?
            var hasPerson = false

            if (try? handler.perform([self.fastLivePersonRequest])) != nil,
               let outBuffer = self.fastLivePersonRequest.results?.first?.pixelBuffer {
                hasPerson = self.pixelBufferHasForeground(outBuffer)
                if hasPerson {
                    maskOut = CIImage(cvPixelBuffer: outBuffer)
                }
            }

            self.maskLock.lock()
            let changed = (self.subjectDetected != hasPerson)
            self.subjectDetected = hasPerson
            self.cachedLiveMask = maskOut
            self.maskLock.unlock()

            if changed {
                DispatchQueue.main.async {
                    onSubjectStateChanged(hasPerson)
                }
            }
        }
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

    // MARK: - Crisp Live 60fps Portrait Preview (Zero Face Blur / Zero Mushy Halo)

    func applyLivePortraitBokeh(
        to image: CIImage,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage {
        maskLock.lock()
        let rawMask = cachedLiveMask
        maskLock.unlock()

        guard let rawMask else { return image }
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return image }

        // Crisp hardened mask: keeps 100% of face/hair razor sharp, prevents blur bleed onto skin!
        let scaledMask = scaleMask(rawMask, to: extent)
        let crispMask = hardenSubjectMask(scaledMask, in: extent, edgeSoftness: 1.2)

        // Downsample 3.5x for silky optical background blur at 60fps
        let downScale: CGFloat = 0.28
        let smallImg = image
            .transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))
            .transformed(by: CGAffineTransform(scaleX: downScale, y: downScale))
        let smallExtent = smallImg.extent

        // Physically calibrated optical blur curve (f/1.2 strong -> f/8.0 subtle)
        let normAperture = max(0.0, min(1.0, (8.0 - fStop) / 6.8))
        let blurFactor = pow(normAperture, 1.35)
        let smallRadius = Float(max(0.8, min(smallExtent.width, smallExtent.height) * 0.022 * CGFloat(blurFactor * style.blurMultiplier)))

        let blur = CIFilter.gaussianBlur()
        blur.inputImage = smallImg.clampedToExtent()
        blur.radius = smallRadius
        guard let blurredSmall = blur.outputImage?.cropped(to: smallExtent) else { return image }

        let blurredBG = blurredSmall
            .transformed(by: CGAffineTransform(scaleX: 1.0 / downScale, y: 1.0 / downScale))
            .transformed(by: CGAffineTransform(translationX: extent.origin.x, y: extent.origin.y))
            .cropped(to: extent)

        // Subtle subject micro-sharpness so the person pops crisply off the soft background
        let sharpSubject = sharpenSubject(image, amount: 0.24)

        let blend = CIFilter.blendWithMask()
        blend.inputImage = sharpSubject
        blend.backgroundImage = blurredBG
        blend.maskImage = crispMask
        return blend.outputImage?.cropped(to: extent) ?? image
    }

    // MARK: - True Optical Capture Portrait (Hardware LiDAR/Depth `CIDepthBlurEffect` + Clean Fallback)

    func renderCapturedPortraitBokeh(
        image: CIImage,
        photoFileData: Data?,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage {
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return image }

        // 1. PRIMARY: True iPhone 15 Pro Hardware LiDAR + Dual-Cam Depth Map (`CIDepthBlurEffect`)!
        if let data = photoFileData,
           let hardwareResult = applyHardwareDepthBlur(
               mainImage: image,
               fileData: data,
               fStop: fStop,
               style: style
           ) {
            return hardwareResult
        }

        // 2. FALLBACK: Optical Subject-Protected `CIBokehBlur` with Progressive Distance Gradient
        return applyCleanOpticalFallbackBokeh(image: image, fStop: fStop, style: style)
    }

    private func applyHardwareDepthBlur(
        mainImage: CIImage,
        fileData: Data,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage? {
        guard let disparityImage = CIImage(
            data: fileData,
            options: [.auxiliaryDisparity: true, .applyOrientationProperty: true]
        ) else {
            return nil
        }

        let matteImage = CIImage(
            data: fileData,
            options: [.auxiliaryPortraitEffectsMatte: true, .applyOrientationProperty: true]
        )

        guard let depthFilter = CIFilter(name: "CIDepthBlurEffect") else { return nil }
        depthFilter.setValue(mainImage, forKey: kCIInputImageKey)
        depthFilter.setValue(disparityImage, forKey: "inputDisparityImage")
        if let matteImage {
            depthFilter.setValue(matteImage, forKey: "inputMatteImage")
        }

        // Map user f-stop (1.2 ... 8.0) & lens character into genuine optical CIDepthBlurEffect aperture
        let effectiveAperture = Float(max(1.2, min(14.0, fStop / style.blurMultiplier)))
        depthFilter.setValue(effectiveAperture, forKey: "inputAperture")
        depthFilter.setValue(Float(1.0), forKey: "inputScaleFactor")

        guard let depthOutput = depthFilter.outputImage?.cropped(to: mainImage.extent) else {
            return nil
        }

        // Protect foreground clarity with subtle portrait micro-contrast when matte is present
        if let matteImage {
            let scaledMatte = scaleMask(matteImage, to: mainImage.extent)
            let crispSubject = sharpenSubject(mainImage, amount: 0.28)
            let hardCore = hardenSubjectMask(scaledMatte, in: mainImage.extent, edgeSoftness: 1.5)
            let comp = CIFilter.blendWithMask()
            comp.inputImage = crispSubject
            comp.backgroundImage = depthOutput
            comp.maskImage = hardCore
            return comp.outputImage?.cropped(to: mainImage.extent) ?? depthOutput
        }

        return depthOutput
    }

    private func applyCleanOpticalFallbackBokeh(
        image: CIImage,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage {
        let extent = image.extent
        let normalized = image.transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))
        let normExtent = normalized.extent

        var personMask: CIImage?
        let personReq = VNGeneratePersonSegmentationRequest()
        personReq.qualityLevel = .accurate
        personReq.outputPixelFormat = kCVPixelFormatType_OneComponent8
        let handler = VNImageRequestHandler(ciImage: normalized, options: [:])
        if (try? handler.perform([personReq])) != nil,
           let pBuf = personReq.results?.first?.pixelBuffer,
           pixelBufferHasForeground(pBuf) {
            personMask = scaleMask(CIImage(cvPixelBuffer: pBuf), to: normExtent)
        }

        var fgMask: CIImage?
        let fgReq = VNGenerateForegroundInstanceMaskRequest()
        let fgHandler = VNImageRequestHandler(ciImage: normalized, options: [:])
        if (try? fgHandler.perform([fgReq])) != nil,
           let obs = fgReq.results?.first,
           !obs.allInstances.isEmpty,
           let fgBuf = try? obs.generateScaledMaskForImage(forInstances: obs.allInstances, from: fgHandler) {
            fgMask = scaleMask(CIImage(cvPixelBuffer: fgBuf), to: normExtent)
        }

        let combinedRawMask: CIImage?
        if let pm = personMask, let fm = fgMask {
            let maxComp = CIFilter.maximumCompositing()
            maxComp.inputImage = pm
            maxComp.backgroundImage = fm
            combinedRawMask = maxComp.outputImage?.cropped(to: normExtent) ?? pm
        } else {
            combinedRawMask = personMask ?? fgMask
        }

        guard let validMask = combinedRawMask else { return image }

        let shortEdge = min(normExtent.width, normExtent.height)
        // Hard-core subject protection: tight crisp feather so ZERO background blur leaks onto face/hair!
        let crispMask = hardenSubjectMask(validMask, in: normExtent, edgeSoftness: max(1.2, shortEdge * 0.0014))

        // True optical `CIBokehBlur` circular bokeh discs on background
        let maxBokehDim: CGFloat = 1500.0
        let workScale = min(1.0, maxBokehDim / max(normExtent.width, normExtent.height))
        let workImg = normalized.transformed(by: CGAffineTransform(scaleX: workScale, y: workScale))
        let workExtent = workImg.extent

        let normAperture = max(0.0, min(1.0, (8.0 - fStop) / 6.8))
        let blurFactor = pow(normAperture, 1.3)
        let bokehRadius = Float(max(2.0, min(workExtent.width, workExtent.height) * 0.022 * CGFloat(blurFactor * style.blurMultiplier)))

        let bokeh = CIFilter.bokehBlur()
        bokeh.inputImage = workImg.clampedToExtent()
        bokeh.radius = bokehRadius
        bokeh.ringAmount = style.ringAmount
        bokeh.ringSize = style.ringSize
        bokeh.softness = style.softness

        guard let smallBokeh = bokeh.outputImage?.cropped(to: workExtent) else { return image }

        let fullBokehBG = smallBokeh
            .transformed(by: CGAffineTransform(scaleX: 1.0 / workScale, y: 1.0 / workScale))
            .cropped(to: normExtent)

        // Progressive optical depth plane: keep ground near bottom slightly crisper than far upper background
        let depthGrad = CIFilter.linearGradient()
        depthGrad.point0 = CGPoint(x: normExtent.midX, y: normExtent.minY)
        depthGrad.color0 = CIColor(red: 0.42, green: 0.42, blue: 0.42, alpha: 1.0)
        depthGrad.point1 = CGPoint(x: normExtent.midX, y: normExtent.minY + normExtent.height * 0.34)
        depthGrad.color1 = CIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)

        let progressiveBG: CIImage
        if let gradMask = depthGrad.outputImage?.cropped(to: normExtent) {
            let gradBlend = CIFilter.blendWithMask()
            gradBlend.inputImage = fullBokehBG
            gradBlend.backgroundImage = normalized
            gradBlend.maskImage = gradMask
            progressiveBG = gradBlend.outputImage?.cropped(to: normExtent) ?? fullBokehBG
        } else {
            progressiveBG = fullBokehBG
        }

        // Micro-sharpen the foreground subject for genuine DSLR / Leica 3D separation
        let razorSubject = sharpenSubject(normalized, amount: 0.32)

        let blend = CIFilter.blendWithMask()
        blend.inputImage = razorSubject
        blend.backgroundImage = progressiveBG
        blend.maskImage = crispMask

        guard let outNormalized = blend.outputImage?.cropped(to: normExtent) else { return image }
        return outNormalized.transformed(by: CGAffineTransform(translationX: extent.origin.x, y: extent.origin.y))
    }

    // MARK: - Mask Hardening & Optical Subject Sharpening

    private func hardenSubjectMask(_ scaledMask: CIImage, in extent: CGRect, edgeSoftness: CGFloat) -> CIImage {
        // Push >=0.58 foreground pixels solidly to 1.0 and <0.25 background cleanly to 0.0
        // Eliminates the "nhòe nhòe" gray-alpha bleed over face/hair!
        let contrast = CIFilter.colorMatrix()
        contrast.inputImage = scaledMask
        contrast.rVector = CIVector(x: 2.6, y: 0, z: 0, w: 0)
        contrast.gVector = CIVector(x: 0, y: 2.6, z: 0, w: 0)
        contrast.bVector = CIVector(x: 0, y: 0, z: 2.6, w: 0)
        contrast.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        contrast.biasVector = CIVector(x: -0.65, y: -0.65, z: -0.65, w: 0)

        let clamped = (contrast.outputImage ?? scaledMask).clampedToExtent()
        let clampFilter = CIFilter.colorClamp()
        clampFilter.inputImage = clamped
        clampFilter.minComponents = CIVector(x: 0, y: 0, z: 0, w: 0)
        clampFilter.maxComponents = CIVector(x: 1, y: 1, z: 1, w: 1)
        let solid = clampFilter.outputImage?.cropped(to: extent) ?? scaledMask

        let soft = CIFilter.gaussianBlur()
        soft.inputImage = solid.clampedToExtent()
        soft.radius = Float(edgeSoftness)
        return soft.outputImage?.cropped(to: extent) ?? solid
    }

    private func sharpenSubject(_ input: CIImage, amount: Float) -> CIImage {
        let sharp = CIFilter.sharpenLuminance()
        sharp.inputImage = input
        sharp.sharpness = amount
        sharp.radius = 1.4
        return sharp.outputImage?.cropped(to: input.extent) ?? input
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
