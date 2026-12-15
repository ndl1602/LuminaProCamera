import AVFoundation
import CoreImage
import Photos
import UIKit

/// Real-time GPU-accelerated 4K / 1080p HEVC video recorder supporting:
/// - Instant 3D LUT baked video
/// - Apple Log / NDL-Log flat high-bitrate cinema recording (up to 55 Mbps @ 4K60)
final class VideoRecorder {
    private var assetWriter: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioInput: AVAssetWriterInput?
    private var pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var outputURL: URL?

    private let writerQueue = DispatchQueue(label: "com.ndl.procam.video.writer", qos: .userInitiated)
    private let ciContext: CIContext
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    private var sessionStarted = false
    private var isWriting = false
    private var videoSize: CGSize = CGSize(width: 2160, height: 3840)

    init(ciContext: CIContext) {
        self.ciContext = ciContext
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

            // Cinema-grade HEVC bitrates for 4K / 60fps / Log
            let bitrate: Int
            if is4K {
                bitrate = fps >= 60 ? 55_000_000 : (isLogMode ? 45_000_000 : 38_000_000)
            } else {
                bitrate = fps >= 60 ? 24_000_000 : 18_000_000
            }

            let videoSettings: [String: Any] = [
                AVVideoCodecKey: AVVideoCodecType.hevc,
                AVVideoWidthKey: evenW,
                AVVideoHeightKey: evenH,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: bitrate,
                    AVVideoExpectedSourceFrameRateKey: fps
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
                    AVEncoderBitRateKey: 192_000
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

    func appendVideoFrame(image: CIImage, timestamp: CMTime) {
        writerQueue.async { [weak self] in
            guard let self, self.isWriting,
                  let writer = self.assetWriter,
                  let vInput = self.videoInput,
                  let adaptor = self.pixelBufferAdaptor,
                  writer.status == .writing,
                  vInput.isReadyForMoreMediaData else { return }

            if !self.sessionStarted {
                writer.startSession(atSourceTime: timestamp)
                self.sessionStarted = true
            }

            guard let pool = adaptor.pixelBufferPool else { return }
            var bufferOut: CVPixelBuffer?
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &bufferOut)
            guard status == kCVReturnSuccess, let pixelBuffer = bufferOut else { return }

            let extent = image.extent
            let scaleX = self.videoSize.width / max(extent.width, 1)
            let scaleY = self.videoSize.height / max(extent.height, 1)
            let scale = max(scaleX, scaleY)
            let scaledW = extent.width * scale
            let scaledH = extent.height * scale
            let dx = (self.videoSize.width - scaledW) / 2.0
            let dy = (self.videoSize.height - scaledH) / 2.0

            let fitted = image
                .transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))
                .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                .transformed(by: CGAffineTransform(translationX: dx, y: dy))

            self.ciContext.render(
                fitted,
                to: pixelBuffer,
                bounds: CGRect(origin: .zero, size: self.videoSize),
                colorSpace: self.colorSpace
            )
            adaptor.append(pixelBuffer, withPresentationTime: timestamp)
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
