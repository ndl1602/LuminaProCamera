import CoreImage
import CoreImage.CIFilterBuiltins
import Metal
import UIKit

/// GPU-accelerated (Metal) image processing pipeline shared identically between
/// the 60fps live viewfinder and full-resolution photo capture ("chụp ăn ngay").
final class ImagePipeline {
    let device: MTLDevice?
    let ciContext: CIContext
    private let srgbColorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    init() {
        let mtlDevice = MTLCreateSystemDefaultDevice()
        self.device = mtlDevice
        if let mtlDevice {
            self.ciContext = CIContext(mtlDevice: mtlDevice, options: [
                .workingColorSpace: CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!,
                .cacheIntermediates: false
            ])
        } else {
            self.ciContext = CIContext(options: [.cacheIntermediates: false])
        }
    }

    /// Applies a flat logarithmic cinema curve (NDL-Log) when hardware Apple Log
    /// isn't active on the current lens/format — preserves shadows & highlights for grading.
    func applyNDLLogEncode(_ input: CIImage) -> CIImage {
        var img = input

        // Lift shadows, roll off highlights gently
        let hs = CIFilter.highlightShadowAdjust()
        hs.inputImage = img
        hs.shadowAmount = 0.65
        hs.highlightAmount = 0.62
        if let res = hs.outputImage { img = res }

        // Flat logarithmic tone curve (toe lift + shoulder compression)
        let curve = CIFilter.toneCurve()
        curve.inputImage = img
        curve.point0 = CGPoint(x: 0.0, y: 0.095)
        curve.point1 = CGPoint(x: 0.25, y: 0.36)
        curve.point2 = CGPoint(x: 0.50, y: 0.54)
        curve.point3 = CGPoint(x: 0.75, y: 0.72)
        curve.point4 = CGPoint(x: 1.0, y: 0.90)
        if let res = curve.outputImage { img = res }

        // Cinema wide-gamut muted saturation
        let ctrl = CIFilter.colorControls()
        ctrl.inputImage = img
        ctrl.saturation = 0.62
        ctrl.contrast = 0.88
        if let res = ctrl.outputImage { img = res }

        return img
    }

    /// Processes a CIImage with Tone & Color Pad, 3D LUT (with intensity blend),
    /// optical film effects (Bloom, Grain, Vignette), and optional Focus Peaking (preview only).
    func process(
        image: CIImage,
        lut: ParsedLUT?,
        lutIntensity: Double,
        toneStyle: ToneStyle,
        filmLook: FilmLook,
        logEncodeFlat: Bool = false,
        showFocusPeaking: Bool = false,
        cropAspect: AspectRatioOption? = nil
    ) -> CIImage {
        var output = image

        // 0. Optional aspect-ratio center crop (used on capture)
        if let aspect = cropAspect {
            output = centerCrop(output, portraitAspect: aspect.portraitAspect)
        }

        // 0.5 Flat LOG encoding (for LOG recording / capture when hardware Apple Log is unavailable)
        if logEncodeFlat {
            output = applyNDLLogEncode(output)
            if showFocusPeaking {
                output = applyFocusPeaking(output)
            }
            return output
        }

        // 1. Tone & Color Pad (iPhone Photographic Styles v2 inspired)
        if !toneStyle.isNeutral {
            output = applyToneStyle(output, style: toneStyle)
        }

        // 2. 3D LUT with smooth intensity blending
        if let lut, lutIntensity > 0.005 {
            let cubeFilter = CIFilter.colorCubeWithColorSpace()
            cubeFilter.inputImage = output
            cubeFilter.cubeDimension = Float(lut.dimension)
            cubeFilter.cubeData = lut.data
            cubeFilter.colorSpace = srgbColorSpace

            if let lutOutput = cubeFilter.outputImage {
                if lutIntensity >= 0.995 {
                    output = lutOutput
                } else {
                    let blend = CIFilter.dissolveTransition()
                    blend.inputImage = output
                    blend.targetImage = lutOutput
                    blend.time = Float(lutIntensity)
                    if let blended = blend.outputImage {
                        output = blended
                    }
                }
            }
        }

        // 3. Optical Film Effects
        if !filmLook.isNeutral {
            output = applyFilmLook(output, look: filmLook)
        }

        // 4. Focus Peaking overlay (Pro Manual Focus helper — preview only)
        if showFocusPeaking {
            output = applyFocusPeaking(output)
        }

        return output
    }

    // MARK: - Tone & Color Pad

    private func applyToneStyle(_ input: CIImage, style: ToneStyle) -> CIImage {
        var img = input

        // Tone (-1..+1): adjusts shadow lift, contrast, and exposure feel
        if abs(style.tone) > 0.01 {
            let colorControls = CIFilter.colorControls()
            colorControls.inputImage = img
            colorControls.brightness = Float(style.tone * 0.08)
            colorControls.contrast = Float(1.0 - style.tone * 0.14)
            colorControls.saturation = Float(1.0 + style.color * 0.45)
            if let res = colorControls.outputImage {
                img = res
            }

            let highlightShadow = CIFilter.highlightShadowAdjust()
            highlightShadow.inputImage = img
            highlightShadow.shadowAmount = Float(max(-0.5, min(0.8, style.tone * 0.45)))
            highlightShadow.highlightAmount = Float(max(0.6, min(1.0, 1.0 - max(0, -style.tone * 0.2))))
            if let res = highlightShadow.outputImage {
                img = res
            }
        } else if abs(style.color) > 0.01 {
            let vibrance = CIFilter.vibrance()
            vibrance.inputImage = img
            vibrance.amount = Float(style.color * 0.75)
            if let res = vibrance.outputImage {
                img = res
            }
        }

        // Warmth (-1..+1): subtle temperature shift
        if abs(style.warmth) > 0.01 {
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = img
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: 6500 - CGFloat(style.warmth * 1200), y: CGFloat(style.warmth * 8))
            if let res = temp.outputImage {
                img = res
            }
        }

        return img
    }

    // MARK: - Optical Film Look (Bloom, Grain, Vignette)

    private func applyFilmLook(_ input: CIImage, look: FilmLook) -> CIImage {
        var img = input
        let extent = input.extent

        // Subtle Highlight Bloom / Halation
        if look.bloom > 0.01 {
            let bloom = CIFilter.bloom()
            bloom.inputImage = img
            bloom.intensity = Float(look.bloom * 0.55)
            bloom.radius = Float(min(extent.width, extent.height) * 0.018)
            if let res = bloom.outputImage {
                img = res.cropped(to: extent)
            }
        }

        // Organic Monochrome Film Grain
        if look.grain > 0.01 {
            if let noise = CIFilter.randomGenerator().outputImage {
                let monoNoise = CIFilter.colorControls()
                monoNoise.inputImage = noise.cropped(to: extent)
                monoNoise.saturation = 0.0
                monoNoise.contrast = Float(0.6 + look.grain * 0.9)

                let alphaMatrix = CIFilter.colorMatrix()
                alphaMatrix.inputImage = monoNoise.outputImage
                alphaMatrix.aVector = CIVector(x: 0, y: 0, z: 0, w: CGFloat(look.grain * 0.16))

                if let grainLayer = alphaMatrix.outputImage {
                    let blend = CIFilter.softLightBlendMode()
                    blend.inputImage = grainLayer
                    blend.backgroundImage = img
                    if let res = blend.outputImage {
                        img = res.cropped(to: extent)
                    }
                }
            }
        }

        // Lens Vignette
        if look.vignette > 0.01 {
            let vig = CIFilter.vignette()
            vig.inputImage = img
            vig.intensity = Float(look.vignette * 1.4)
            vig.radius = Float(1.6)
            if let res = vig.outputImage {
                img = res.cropped(to: extent)
            }
        }

        return img
    }

    // MARK: - Focus Peaking (Green Edge Highlight for Manual Focus)

    private func applyFocusPeaking(_ input: CIImage) -> CIImage {
        let edges = CIFilter.edges()
        edges.inputImage = input
        edges.intensity = 6.0

        guard let edgeImg = edges.outputImage else { return input }

        let greenTint = CIFilter.colorMatrix()
        greenTint.inputImage = edgeImg
        greenTint.rVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        greenTint.gVector = CIVector(x: 0.3, y: 0.9, z: 0.3, w: 0)
        greenTint.bVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        greenTint.aVector = CIVector(x: 0.33, y: 0.33, z: 0.33, w: 0)

        guard let greenEdges = greenTint.outputImage else { return input }

        let composite = CIFilter.sourceOverCompositing()
        composite.inputImage = greenEdges
        composite.backgroundImage = input
        return composite.outputImage?.cropped(to: input.extent) ?? input
    }

    // MARK: - Live Luminance Histogram (32 Bins)

    func computeHistogram(from image: CIImage, bins: Int = 32) -> [Float] {
        // Downscale fast for real-time histogram
        let scale = min(1.0, 240.0 / max(image.extent.width, 1.0))
        let small = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))

        let histFilter = CIFilter.areaHistogram()
        histFilter.inputImage = small
        histFilter.extent = small.extent
        histFilter.count = bins
        histFilter.scale = 1.0

        guard let histImage = histFilter.outputImage else {
            return Array(repeating: 0, count: bins)
        }

        var pixelData = [UInt8](repeating: 0, count: bins * 4)
        ciContext.render(
            histImage,
            toBitmap: &pixelData,
            rowBytes: bins * 4,
            bounds: CGRect(x: 0, y: 0, width: bins, height: 1),
            format: .RGBA8,
            colorSpace: srgbColorSpace
        )

        var values = [Float](repeating: 0, count: bins)
        var maxVal: Float = 1.0
        for i in 0..<bins {
            let r = Float(pixelData[i * 4])
            let g = Float(pixelData[i * 4 + 1])
            let b = Float(pixelData[i * 4 + 2])
            let luma = 0.299 * r + 0.587 * g + 0.114 * b
            values[i] = luma
            if luma > maxVal { maxVal = luma }
        }
        return values.map { $0 / maxVal }
    }

    // MARK: - Center Aspect Crop

    private func centerCrop(_ image: CIImage, portraitAspect: CGFloat) -> CIImage {
        let extent = image.extent
        let currentAspect = extent.width / max(extent.height, 1)
        if abs(currentAspect - portraitAspect) < 0.01 {
            return image
        }

        var cropRect = extent
        if currentAspect > portraitAspect {
            // Too wide -> crop width
            let targetWidth = extent.height * portraitAspect
            cropRect = CGRect(
                x: extent.origin.x + (extent.width - targetWidth) / 2.0,
                y: extent.origin.y,
                width: targetWidth,
                height: extent.height
            )
        } else {
            // Too tall -> crop height
            let targetHeight = extent.width / portraitAspect
            cropRect = CGRect(
                x: extent.origin.x,
                y: extent.origin.y + (extent.height - targetHeight) / 2.0,
                width: extent.width,
                height: targetHeight
            )
        }
        return image.cropped(to: cropRect)
    }

    // MARK: - Encode Final Photo Data

    func encodeHEIFOrJPEG(from image: CIImage) -> Data? {
        if let heif = ciContext.heifRepresentation(
            of: image,
            format: .RGBA8,
            colorSpace: srgbColorSpace,
            options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.93]
        ) {
            return heif
        }
        return ciContext.jpegRepresentation(
            of: image,
            colorSpace: srgbColorSpace,
            options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.94]
        )
    }
}
