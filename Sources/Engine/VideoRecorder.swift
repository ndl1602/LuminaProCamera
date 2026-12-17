import AVFoundation
import CoreImage
import Metal
import Photos
import UIKit

/// Zero-Lag GPU 4K / 1080p HEVC Video Recorder:
/// - Dedicated Metal `CIContext` isolated from the live viewfinder (ZERO GPU lock contention!).
/// - Atomic backpressure drop guard (`isRenderingFrame`) so 4K frames NEVER pile up into stutter/lag!
/// - Direct zero-copy `CVPixelBuffer` fast path when recording clean ungraded video!
final class VideoRecorder {
    private var assetWriter: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioInput: AVAssetWriterInput?
    private var pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var outputURL: URL?

    private let writerQueue = DispatchQueue(label: "com.ndl.procam.video.writer", qos: .userInitiated)
    private let renderContext: CIContext
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    private let busyLock = NSLock()
    private var isBusyEncodingFrame = false
    private var sessionStarted = false
    private var isWriting = false
    private var videoSize: CGSize = CGSize(width: 2160, height: 3840)

    init() {
        if let mtl = MTLCreateSystemDefaultDevice() {
            self.renderContext = CIContext(mtlDevice: mtl, options: [
                .workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                .cacheIntermediates: false
            ])
        } else {
            self.renderContext = CIContext(options: [.cacheIntermediates: false])
        }
    }

    func startRecording(
        width: Int,
        height: Int,
        fps: Int,
        is4K: Bool,
        isLogMode: Bool,
        hasAudio: Bool
    ) {
        writerQueue.async { [weak self] in
            guard let self, !self.isWriting else { return }

            let evenW = max(2, width - (width % 2))
            let evenH = max(2, height - (height % 2))
            self.videoSize = CGSize(width: evenW, height: evenH)

            let prefix = isLogMode ? "NDLProCam_LOG" : "NDLProCam"
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(prefix)_\(Int(Date().timeIntervalSince1970)).mov")
            try? FileManager.default.removeItem(at: url)

            guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mov) else { return }

            // Balanced high-quality HEVC bitrates that Apple's hardware encoder handles smoothly with zero drop
            let bitrate: Int
            if is4K {
                bitrate = fps >= 60 ? 42_000_000 : (isLogMode ? 36_000_000 : 30_000_000)
            } else {
                bitrate = fps >= 60 ? 20_000_000 : 14_000_000
            }

            let videoSettings: [String: Any] = [
                AVVideoCodecKey: AVVideoCodecType.hevc,
                AVVideoWidthKey: evenW,
                AVVideoHeightKey: evenH,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: bitrate,
                    AVVideoExpectedSourceFrameRateKey: fps,
                    AVVideoAllowFrameReorderingKey: false // Zero B-frame latency for silky real-time encoding!
                ]
            ]

            let vInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
            vInput.expectsMediaDataInRealTime = true

            let sourceAttrs: [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: evenW,
                kCVPixelBufferHeightKey as String: evenH,
                kCVPixelBufferMetalCompatibilityKey as String: true
            ]
            let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                assetWriterInput: vInput,
                sourcePixelBufferAttributes: sourceAttrs
            )

            if writer.canAdd(vInput) {
                writer.add(vInput)
            }

            var aInput: AVAssetWriterInput?
            if hasAudio {
                let audioSettings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: 48000,
                    AVNumberOfChannelsKey: 2,
                    AVEncoderBitRateKey: 160_000
                ]
                let input = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
                input.expectsMediaDataInRealTime = true
                if writer.canAdd(input) {
                    writer.add(input)
                    aInput = input
                }
            }

            writer.startWriting()
            self.assetWriter = writer
            self.videoInput = vInput
            self.audioInput = aInput
            self.pixelBufferAdaptor = adaptor
            self.outputURL = url
            self.sessionStarted = false
            self.isWriting = true
        }
    }

    /// Accepts either a raw `CVPixelBuffer` (fast zero-copy pass-through when ungraded)
    /// or a GPU-graded `CIImage` — strictly drops overlapping frames if hardware encoder is busy!
    func appendVideoFrame(
        rawBuffer: CVPixelBuffer?,
        gradedImage: CIImage?,
        timestamp: CMTime
    ) {
        // Non-blocking backpressure check: never let 4K frames pile up and choke preview!
        busyLock.lock()
        if isBusyEncodingFrame {
            busyLock.unlock()
            return
        }
        isBusyEncodingFrame = true
        busyLock.unlock()

        writerQueue.async { [weak self] in
            guard let self else { return }
            defer {
                self.busyLock.lock()
                self.isBusyEncodingFrame = false
                self.busyLock.unlock()
            }

            guard self.isWriting,
                  let writer = self.assetWriter,
                  let vInput = self.videoInput,
                  let adaptor = self.pixelBufferAdaptor,
                  writer.status == .writing,
                  vInput.isReadyForMoreMediaData else { return }

            if !self.sessionStarted {
                writer.startSession(atSourceTime: timestamp)
                self.sessionStarted = true
            }

            // Ultra-fast zero-copy path when recording raw sensor buffer matching target dimensions!
            if let rawBuffer, gradedImage == nil,
               CVPixelBufferGetWidth(rawBuffer) == Int(self.videoSize.width),
               CVPixelBufferGetHeight(rawBuffer) == Int(self.videoSize.height) {
                adaptor.append(rawBuffer, withPresentationTime: timestamp)
                return
            }

            guard let image = gradedImage ?? rawBuffer.map({ CIImage(cvPixelBuffer: $0) }),
                  let pool = adaptor.pixelBufferPool else { return }

            autoreleasepool {
                var bufferOut: CVPixelBuffer?
                let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &bufferOut)
                guard status == kCVReturnSuccess, let pixelBuffer = bufferOut else { return }

                let extent = image.extent
                let targetW = self.videoSize.width
                let targetH = self.videoSize.height

                let toRender: CIImage
                if abs(extent.width - targetW) < 2 && abs(extent.height - targetH) < 2 && extent.origin == .zero {
                    toRender = image
                } else {
                    let scaleX = targetW / max(extent.width, 1)
                    let scaleY = targetH / max(extent.height, 1)
                    let scale = max(scaleX, scaleY)
                    let scaledW = extent.width * scale
                    let scaledH = extent.height * scale
                    let dx = (targetW - scaledW) / 2.0
                    let dy = (targetH - scaledH) / 2.0
                    toRender = image
                        .transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))
                        .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                        .transformed(by: CGAffineTransform(translationX: dx, y: dy))
                }

                self.renderContext.render(
                    toRender,
                    to: pixelBuffer,
                    bounds: CGRect(origin: .zero, size: self.videoSize),
                    colorSpace: self.colorSpace
                )
                adaptor.append(pixelBuffer, withPresentationTime: timestamp)
            }
        }
    }

    func appendAudioSample(_ sampleBuffer: CMSampleBuffer) {
        writerQueue.async { [weak self] in
            guard let self, self.isWriting, self.sessionStarted,
                  let writer = self.assetWriter,
                  let aInput = self.audioInput,
                  writer.status == .writing,
                  aInput.isReadyForMoreMediaData else { return }
            aInput.append(sampleBuffer)
        }
    }

    func stopRecording(label: String, completion: @escaping (Bool, String) -> Void) {
        writerQueue.async { [weak self] in
            guard let self, self.isWriting, let writer = self.assetWriter, let url = self.outputURL else {
                DispatchQueue.main.async { completion(false, "Không có video đang quay") }
                return
            }

            self.isWriting = false
            self.videoInput?.markAsFinished()
            self.audioInput?.markAsFinished()

            writer.finishWriting { [weak self] in
                self?.assetWriter = nil
                self?.videoInput = nil
                self?.audioInput = nil
                self?.pixelBufferAdaptor = nil
                self?.sessionStarted = false

                guard writer.status == .completed else {
                    try? FileManager.default.removeItem(at: url)
                    DispatchQueue.main.async { completion(false, "Lỗi xuất video") }
                    return
                }

                PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                } completionHandler: { success, _ in
                    try? FileManager.default.removeItem(at: url)
                    DispatchQueue.main.async {
                        completion(success, success ? "Đã lưu Video \(label)" : "Cần cấp quyền Thư viện Ảnh")
                    }
                }
            }
        }
    }
}
