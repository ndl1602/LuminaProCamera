import CoreImage
import Metal
import QuartzCore
import SwiftUI
import UIKit

/// Direct `CAMetalLayer` background-queue renderer — does 100% of GPU CoreImage + Metal
/// rendering off the main thread so SwiftUI touches & animations stay locked at 120Hz.
struct MetalPreviewView: UIViewRepresentable {
    let camera: CameraManager

    func makeUIView(context: Context) -> MetalLayerContainerView {
        let view = MetalLayerContainerView(pipeline: camera.pipeline)
        camera.onFrameRendered = { [weak view] image in
            view?.renderOnVideoQueue(image: image)
        }
        return view
    }

    func updateUIView(_ uiView: MetalLayerContainerView, context: Context) {}
}

final class MetalLayerContainerView: UIView {
    override class var layerClass: AnyClass {
        CAMetalLayer.self
    }

    private var metalLayer: CAMetalLayer {
        // Guaranteed by layerClass
        layer as! CAMetalLayer
    }

    private let ciContext: CIContext
    private let commandQueue: MTLCommandQueue?
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    private let sizeLock = NSLock()
    private var cachedDrawableSize: CGSize = .zero

    init(pipeline: ImagePipeline) {
        self.ciContext = pipeline.ciContext
        self.commandQueue = pipeline.device?.makeCommandQueue()
        super.init(frame: .zero)

        backgroundColor = .black
        isOpaque = true
        contentScaleFactor = min(UIScreen.main.scale, 2.0) // 2x Retina is crisp & 2.25x faster than 3x

        metalLayer.device = pipeline.device ?? MTLCreateSystemDefaultDevice()
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.framebufferOnly = false
        metalLayer.presentsWithTransaction = false
        metalLayer.isOpaque = true
        metalLayer.maximumDrawableCount = 3
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = contentScaleFactor
        let newSize = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        guard newSize.width > 0, newSize.height > 0 else { return }
        metalLayer.drawableSize = newSize
        sizeLock.lock()
        cachedDrawableSize = newSize
        sizeLock.unlock()
    }

    /// Called directly on `videoQueue` — ZERO main-thread dispatch!
    func renderOnVideoQueue(image: CIImage) {
        sizeLock.lock()
        let drawableSize = cachedDrawableSize
        sizeLock.unlock()

        guard drawableSize.width > 2, drawableSize.height > 2 else { return }
        let imgExtent = image.extent
        guard imgExtent.width > 0, imgExtent.height > 0 else { return }

        autoreleasepool {
            guard let drawable = metalLayer.nextDrawable(),
                  let commandBuffer = commandQueue?.makeCommandBuffer() else {
                return
            }

            let scaleX = drawableSize.width / imgExtent.width
            let scaleY = drawableSize.height / imgExtent.height
            let scale = max(scaleX, scaleY)

            let scaledWidth = imgExtent.width * scale
            let scaledHeight = imgExtent.height * scale
            let offsetX = (drawableSize.width - scaledWidth) / 2.0
            let offsetY = (drawableSize.height - scaledHeight) / 2.0

            let transformed = image
                .transformed(by: CGAffineTransform(translationX: -imgExtent.origin.x, y: -imgExtent.origin.y))
                .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                .transformed(by: CGAffineTransform(translationX: offsetX, y: offsetY))

            let destBounds = CGRect(origin: .zero, size: drawableSize)
            ciContext.render(
                transformed,
                to: drawable.texture,
                commandBuffer: commandBuffer,
                bounds: destBounds,
                colorSpace: colorSpace
            )
            commandBuffer.present(drawable)
            commandBuffer.commit()
        }
    }
}
