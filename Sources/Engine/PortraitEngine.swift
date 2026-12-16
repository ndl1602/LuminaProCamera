import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import Vision

/// Neural Engine + Metal Optical Portrait Bokeh Engine for iPhone 15 Pro (A17 Pro).
/// Supports BOTH people (`VNGeneratePersonSegmentationRequest`) AND objects/pets/food/flowers
/// (`VNGenerateForegroundInstanceMaskRequest`) in live viewfinder preview and high-res capture.
final class PortraitEngine {
    private let visionQueue = DispatchQueue(label: "com.ndl.procam.portrait.vision", qos: .userInteractive)
    private let metricContext = CIContext(options: [.cacheIntermediates: false])
    private let maskLock = NSLock()

    private var cachedLiveMask: CIImage?
    private var isInferring = false
    private var liveFrameTick = 0
    private(set) var subjectDetected = false

    private lazy var livePersonRequest: VNGeneratePersonSegmentationRequest = {
        let req = VNGeneratePersonSegmentationRequest()
        req.qualityLevel = .balanced
        req.outputPixelFormat = kCVPixelFormatType_OneComponent8
        return req
    }()

    func reset() {
        maskLock.lock()
        cachedLiveMask = nil
        subjectDetected = false
        maskLock.unlock()
    }

    // MARK: - Non-Blocking Live Viewfinder Mask Inference (~12-15 Hz on Neural Engine)

    func updateLiveMaskAsync(from frame: CIImage, onSubjectStateChanged: @escaping (Bool) -> Void) {
        liveFrameTick += 1
        // Throttle initiation slightly; skip immediately if Neural Engine is still busy
        maskLock.lock()
        if isInferring {
            maskLock.unlock()
            return
        }
        isInferring = true
        let tick = liveFrameTick
        maskLock.unlock()

        // Downscale input frame slightly for ultra-fast <6ms live segmentation
        let extent = frame.extent
        let scale = min(1.0, 512.0 / max(extent.width, extent.height, 1.0))
        let smallFrame = frame
            .transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))

        visionQueue.async { [weak self] in
            guard let self else { return }
            defer {
                self.maskLock.lock()
                self.isInferring = false
                self.maskLock.unlock()
            }

            var maskOut: CIImage?

            // 1. Try fast Person Segmentation first
            let personHandler = VNImageRequestHandler(ciImage: smallFrame, options: [:])
            if (try? personHandler.perform([self.livePersonRequest])) != nil,
               let pixelBuffer = self.livePersonRequest.results?.first?.pixelBuffer {
                let rawMask = CIImage(cvPixelBuffer: pixelBuffer)
                if self.hasMeaningfulSubject(in: rawMask) {
                    maskOut = rawMask
                }
            }

            // 2. Fallback to iOS 17 Class-Agnostic Foreground Subject Mask (pets, coffee, food, flowers, products)
            if maskOut == nil && tick % 2 == 0 {
                let fgReq = VNGenerateForegroundInstanceMaskRequest()
                let fgHandler = VNImageRequestHandler(ciImage: smallFrame, options: [:])
                if (try? fgHandler.perform([fgReq])) != nil,
                   let obs = fgReq.results?.first,
                   !obs.allInstances.isEmpty,
                   let fgBuffer = try? obs.generateScaledMaskForImage(forInstances: obs.allInstances, from: fgHandler) {
                    maskOut = CIImage(cvPixelBuffer: fgBuffer)
                }
            }

            let detected = (maskOut != nil)
            self.maskLock.lock()
            let changed = (self.subjectDetected != detected)
            self.subjectDetected = detected
            self.cachedLiveMask = maskOut
            self.maskLock.unlock()

            if changed {
                DispatchQueue.main.async {
                    onSubjectStateChanged(detected)
                }
            }
        }
    }

    func currentLiveMask() -> CIImage? {
        maskLock.lock()
        defer { maskLock.unlock() }
        return cachedLiveMask
    }

    // MARK: - Live 60fps GPU Bokeh Composite

    func applyLivePortraitBokeh(
        to image: CIImage,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage {
        guard let rawMask = currentLiveMask() else { return image }
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return image }

        let scaledMask = scaleAndFeatherMask(rawMask, to: extent, featherRadius: min(extent.width, extent.height) * 0.004)

        // Convert f-stop (f/1.2 -> strong blur, f/11 -> subtle blur) into pixel blur radius
        let blurStrength = max(0.08, min(1.0, (2.2 / max(fStop, 1.1))))
        let maxRadius = min(extent.width, extent.height) * 0.032 * CGFloat(style.blurMultiplier)
        let radius = Float(max(2.0, maxRadius * CGFloat(blurStrength)))

        let blur = CIFilter.gaussianBlur()
        blur.inputImage = image.clampedToExtent()
        blur.radius = radius
        guard var blurredBG = blur.outputImage?.cropped(to: extent) else { return image }

        // Subtle background contrast softening for 3D subject pop (Canon 85L / Leica look)
        if style == .canon85L {
            let ctrl = CIFilter.colorControls()
            ctrl.inputImage = blurredBG
            ctrl.contrast = 0.95
            ctrl.brightness = -0.01
            if let res = ctrl.outputImage { blurredBG = res }
        }

        let blend = CIFilter.blendWithMask()
        blend.inputImage = image
        blend.backgroundImage = blurredBG
        blend.maskImage = scaledMask
        return blend.outputImage?.cropped(to: extent) ?? image
    }

    // MARK: - High-Resolution Capture Optical Bokeh (`CIBokehBlur` Circular Specular Discs)

    func renderCapturedPortraitBokeh(
        image: CIImage,
        fStop: Double,
        style: PortraitLensStyle
    ) -> CIImage {
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return image }

        // Normalize origin to (0,0) for Vision alignment
        let normalized = image.transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))
        let normExtent = normalized.extent

        // Run accurate Person Segmentation + iOS 17 Foreground Subject Mask and combine if both exist
        var personMask: CIImage?
        let personReq = VNGeneratePersonSegmentationRequest()
        personReq.qualityLevel = .accurate
        personReq.outputPixelFormat = kCVPixelFormatType_OneComponent8
        let handler = VNImageRequestHandler(ciImage: normalized, options: [:])
        if (try? handler.perform([personReq])) != nil,
           let pBuf = personReq.results?.first?.pixelBuffer {
            let m = CIImage(cvPixelBuffer: pBuf)
            if hasMeaningfulSubject(in: m) {
                personMask = scaleMask(m, to: normExtent)
            }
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
            // Maximum composite keeps both hair-accurate person mask AND objects held in hand!
            let maxComp = CIFilter.maximumCompositing()
            maxComp.inputImage = pm
            maxComp.backgroundImage = fm
            combinedRawMask = maxComp.outputImage?.cropped(to: normExtent) ?? pm
        } else {
            combinedRawMask = personMask ?? fgMask
        }

        guard let validMask = combinedRawMask else {
            return image
        }

        let shortEdge = min(normExtent.width, normExtent.height)
        let featheredMask = featherMask(validMask, in: normExtent, radius: shortEdge * 0.0024)

        // Render true optical circular specular bokeh (`CIFilter.bokehBlur`) at optimal ~1800px working resolution
        // for lush cinema-sized bokeh discs, blazing speed (<0.2s), and low memory even on 48MP captures!
        let maxBokehDim: CGFloat = 1800.0
        let workScale = min(1.0, maxBokehDim / max(normExtent.width, normExtent.height))
        let workImg = normalized.transformed(by: CGAffineTransform(scaleX: workScale, y: workScale))
        let workExtent = workImg.extent

        let blurStrength = max(0.08, min(1.0, (2.2 / max(fStop, 1.1))))
        let bokehRadius = Float(max(3.0, min(workExtent.width, workExtent.height) * 0.028 * CGFloat(blurStrength * style.blurMultiplier)))

        let bokeh = CIFilter.bokehBlur()
        bokeh.inputImage = workImg.clampedToExtent()
        bokeh.radius = bokehRadius
        bokeh.ringAmount = style.ringAmount
        bokeh.ringSize = style.ringSize
        bokeh.softness = style.softness

        guard let smallBokeh = bokeh.outputImage?.cropped(to: workExtent) else {
            return image
        }

        // Upscale optical bokeh background smoothly back to full native resolution
        var fullBokehBG = smallBokeh
            .transformed(by: CGAffineTransform(scaleX: 1.0 / workScale, y: 1.0 / workScale))
            .cropped(to: normExtent)

        if style == .canon85L {
            let ctrl = CIFilter.colorControls()
            ctrl.inputImage = fullBokehBG
            ctrl.contrast = 0.95
            ctrl.brightness = -0.01
            if let res = ctrl.outputImage { fullBokehBG = res.cropped(to: normExtent) }
        }

        // Blend 100% razor-sharp native foreground subject over creamy optical bokeh background
        let blend = CIFilter.blendWithMask()
        blend.inputImage = normalized
        blend.backgroundImage = fullBokehBG
        blend.maskImage = featheredMask

        guard let outNormalized = blend.outputImage?.cropped(to: normExtent) else {
            return image
        }
        return outNormalized.transformed(by: CGAffineTransform(translationX: extent.origin.x, y: extent.origin.y))
    }

    // MARK: - Mask Utilities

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

    private func featherMask(_ scaledMask: CIImage, in extent: CGRect, radius: CGFloat) -> CIImage {
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = scaledMask.clampedToExtent()
        blur.radius = Float(max(1.0, radius))
        return blur.outputImage?.cropped(to: extent) ?? scaledMask
    }

    private func scaleAndFeatherMask(_ mask: CIImage, to targetExtent: CGRect, featherRadius: CGFloat) -> CIImage {
        let scaled = scaleMask(mask, to: targetExtent)
        return featherMask(scaled, in: targetExtent, radius: featherRadius)
    }

    /// Fast area-average check to see if the person mask actually found a person (>1.5% coverage)
    private func hasMeaningfulSubject(in mask: CIImage) -> Bool {
        let ext = mask.extent
        guard ext.width > 0, ext.height > 0 else { return false }
        let avg = CIFilter.areaAverage()
        avg.inputImage = mask
        avg.extent = ext
        guard let out = avg.outputImage else { return false }
        var pixel = [UInt8](repeating: 0, count: 4)
        metricContext.render(
            out,
            toBitmap: &pixel,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: nil
        )
        return pixel[0] > 4 // > ~1.5% white area
    }
}
