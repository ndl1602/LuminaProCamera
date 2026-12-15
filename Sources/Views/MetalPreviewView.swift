import CoreImage
import MetalKit
import SwiftUI

/// Zero-copy GPU Metal viewfinder displaying 60fps 3D LUT graded frames.
struct MetalPreviewView: UIViewRepresentable {
    let camera: CameraManager

    func makeCoordinator() -> Coordinator {
        Coordinator(pipeline: camera.pipeline)
    }

    func makeUIView(context: Context) -> MTKView {
        let mtkView = MTKView()
        mtkView.device = camera.pipeline.device ?? MTLCreateSystemDefaultDevice()
        mtkView.framebufferOnly = false
        mtkView.enableSetNeedsDisplay = false
        mtkView.isPaused = true
        mtkView.backgroundColor = .black
        mtkView.contentMode = .scaleAspectFill
        mtkView.delegate = context.coordinator

        camera.onFrameRendered = { [weak mtkView, weak coordinator = context.coordinator] image in
            coordinator?.latestImage = image
            DispatchQueue.main.async {
                mtkView?.draw()
            }
        }
        return mtkView
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}

    final class Coordinator: NSObject, MTKViewDelegate {
        private let ciContext: CIContext
        private let commandQueue: MTLCommandQueue?
        private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        private let lock = NSLock()
        private var _latestImage: CIImage?

        var latestImage: CIImage? {
            get {
                lock.lock()
                defer { lock.unlock() }
                return _latestImage
            }
            set {
                lock.lock()
                _latestImage = newValue
                lock.unlock()
            }
        }

        init(pipeline: ImagePipeline) {
            self.ciContext = pipeline.ciContext
            self.commandQueue = pipeline.device?.makeCommandQueue()
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let image = latestImage,
                  let drawable = view.currentDrawable,
                  let commandBuffer = commandQueue?.makeCommandBuffer() else {
                return
            }

            let drawableSize = view.drawableSize
            guard drawableSize.width > 0, drawableSize.height > 0 else { return }

            let imgExtent = image.extent
            guard imgExtent.width > 0, imgExtent.height > 0 else { return }

            // Aspect-fill scaling to match viewfinder frame cleanly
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
