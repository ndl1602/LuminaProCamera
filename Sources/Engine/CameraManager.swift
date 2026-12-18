import AVFoundation
import CoreImage
import CoreMotion
import Photos
import SwiftUI
import UIKit

/// Isolated telemetry observable so 10-15Hz Pro Mode updates (Histogram, Horizon Level, ISO/SS)
/// NEVER trigger SwiftUI re-renders of ContentView or the 148-LUT strip!
final class ProTelemetry: ObservableObject {
    @Published var liveISO: Int = 100
    @Published var liveShutterLabel: String = "1/120"
    @Published var histogramBins: [Float] = Array(repeating: 0, count: 32)
    @Published var rollAngleDegrees: Double = 0.0
}

/// Main AVFoundation + Metal + CoreMotion camera controller engineered for iPhone 15 Pro.
final class CameraManager: NSObject, ObservableObject {
    // MARK: - Published UI State
    @Published var isAuthorized = false
    @Published var permissionDenied = false
    @Published var statusToast: String?
    @Published var isCapturing = false
    @Published var lastCapturedThumbnail: UIImage?
    @Published var lastCapturedPreviewImage: UIImage?
    @Published var recentAssetIDs: [String] = []
    @Published var isUsingFrontCamera = false

    // Instant & Hybrid Mode
    @Published var isProMode = false {
        didSet {
            syncRenderState()
            updateMotionMonitoring()
        }
    }
    @Published var selectedGenre: LUTCategory = .all
    @Published var selectedLUT: LUTPreset = .none {
        didSet { updateActiveLUT() }
    }
    @Published var lutIntensity: Double = 0.85
    @Published var toneStyle = ToneStyle()
    @Published var filmLook = FilmLook()

    // Framing, Portrait Bokeh, 4K Video & 8 Cinema Log Profiles
    @Published var captureMode: CaptureMode = .photo
    @Published var portraitAperture: Double = 1.8 {
        didSet { syncRenderState() }
    }
    @Published var portraitLensStyle: PortraitLensStyle = .noctilux {
        didSet { syncRenderState() }
    }
    @Published var portraitSubjectDetected = false
    @Published var portraitHardwareDepthActive = false
    @Published var videoResolution: VideoResolution = .uhd4K
    @Published var videoFPS: VideoFrameRate = .fps30
    @Published var logProfile: CinemaLogProfile = .off {
        didSet { updateActiveLogCubes() }
    }
    @Published var logViewLUTEnabled: Bool = true {
        didSet { syncRenderState() }
    }
    @Published var isHardwareAppleLogActive = false
    @Published var frameStyle: FrameStyle = .none
    @Published var isRecordingVideo = false
    @Published var recordingSeconds: Int = 0
    @Published var focalLength: FocalLengthOption = .mm24
    /// Live zoom multiplier relative to 24mm 1x (0.5x = 13mm ... 10.0x = 240mm)
    @Published var displayZoom: Double = 1.0
    @Published var aspectRatio: AspectRatioOption = .ratio4x3
    @Published var captureQuality: CaptureQuality = .heif48
    @Published var flashMode: AVCaptureDevice.FlashMode = .off
    @Published var timerMode: TimerMode = .off
    @Published var gridStyle: GridStyle = .thirds
    @Published var countdownRemaining: Int = 0
    @Published var isProRAWSupported = false

    // Pro Manual Controls
    @Published var activeProParam: ProDialParameter = .ev
    @Published var evBias: Double = 0.0
    @Published var isManualExposure = false
    @Published var isoValue: Float = 100
    @Published var minISO: Float = 32
    @Published var maxISO: Float = 3200
    @Published var shutterSpeedSeconds: Double = 1.0 / 120.0
    @Published var isManualWB = false
    @Published var wbKelvin: Float = 5500
    @Published var isManualFocus = false
    @Published var lensPosition: Float = 0.5
    @Published var focusPeakingEnabled = false
    @Published var zebraStripesEnabled = false {
        didSet { syncRenderState() }
    }
    @Published var isComparingOriginal = false {
        didSet { syncRenderState() }
    }
    @Published var stabilizationEnabled = true
    @Published var isTorchOn = false
    @Published var filmDateStampEnabled = false
    @Published var volumeShutterEnabled = true
    @Published var mirrorFrontCamera = true
    @Published var focusIndicatorPoint: CGPoint?
    @Published var isAEAFSecured = false

    // Isolated Pro Telemetry (Zero main-UI re-render overhead!)
    let proTelemetry = ProTelemetry()

    // MARK: - Core Engines
    let pipeline = ImagePipeline()
    let portraitEngine = PortraitEngine()
    let aiDirector = AIDirectorEngine()
    let lutLibrary = LUTLibrary()
    var onFrameRendered: ((CIImage) -> Void)?

    // MARK: - Private AVFoundation & Threading
    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.ndl.procam.session", qos: .userInitiated)
    private let videoQueue = DispatchQueue(label: "com.ndl.procam.video", qos: .userInteractive)
    private let lutQueue = DispatchQueue(label: "com.ndl.procam.lutloader", qos: .userInitiated)
    private let photoSaveQueue = DispatchQueue(label: "com.ndl.procam.photosave", qos: .userInitiated)
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let depthOutput = AVCaptureDepthDataOutput()
    private let depthOutputQueue = DispatchQueue(label: "com.ndl.procam.depthoutput", qos: .userInteractive)
    private let audioOutput = AVCaptureAudioDataOutput()
    private let audioQueue = DispatchQueue(label: "com.luminapro.camera.audio", qos: .userInitiated)
    private lazy var videoRecorder = VideoRecorder()
    private let motionManager = CMMotionManager()
    private var hasAudioInput = false
    private var recordingTimer: Timer?
    private var lastFrameSize: CGSize = CGSize(width: 1080, height: 1920)
    private let zoomLock = NSLock()
    private var pendingContinuousZoom: Double?
    private var isDrainingZoom = false

    private var videoInput: AVCaptureDeviceInput?
    private var currentDevice: AVCaptureDevice?
    private var base1xZoomFactor: CGFloat = 1.0
    private var activeParsedLUT: ParsedLUT?
    private var frameCounter: Int = 0
    private var pendingRawData: Data?
    private var captureTimer: Timer?

    // Snapshot of parameters read lock-free on videoQueue
    private let stateLock = NSLock()
    private var renderLUT: ParsedLUT?
    private var renderLUTIntensity: Double = 0.85
    private var renderToneStyle = ToneStyle()
    private var renderFilmLook = FilmLook()
    private var renderFocusPeaking = false
    private var renderZebraStripes = false
    private var renderCompareOriginal = false
    private var renderProMode = false
    private var renderLogProfile: CinemaLogProfile = .off
    private var renderLogViewLUT = true
    private var renderHardwareAppleLog = false
    private var renderIsPortrait = false
    private var renderPortraitAperture: Double = 1.4
    private var renderPortraitStyle: PortraitLensStyle = .noctilux
    private var activeLogEncoderCube: ParsedLUT?
    private var activeDeLogCube: ParsedLUT?

    override init() {
        super.init()
        loadPreferences()
        // Default to Fuji Classic Chrome (or Fuji Reala Ace) on first launch
        if let classic = lutLibrary.presets.first(where: { $0.id == "fuji_classic_chrome" }) {
            self.selectedLUT = classic
            self.activeParsedLUT = lutLibrary.parsedLUT(for: classic)
            self.renderLUT = self.activeParsedLUT
        }
        syncRenderState()
    }

    // MARK: - Persistent App Preferences (UserDefaults)

    private enum PrefKey {
        static let captureQuality = "NDLProCam.captureQuality"
        static let aspectRatio = "NDLProCam.aspectRatio"
        static let gridStyle = "NDLProCam.gridStyle"
        static let frameStyle = "NDLProCam.frameStyle"
        static let filmDateStamp = "NDLProCam.filmDateStamp"
        static let videoResolution = "NDLProCam.videoResolution"
        static let videoFPS = "NDLProCam.videoFPS"
        static let stabilization = "NDLProCam.stabilization"
        static let logViewLUT = "NDLProCam.logViewLUT"
        static let aiEnabled = "NDLProCam.aiEnabled"
        static let portraitLens = "NDLProCam.portraitLens"
        static let portraitAperture = "NDLProCam.portraitAperture"
        static let volumeShutter = "NDLProCam.volumeShutter"
        static let mirrorFront = "NDLProCam.mirrorFront"
        static let isProMode = "NDLProCam.isProMode"
        static let zebraStripes = "NDLProCam.zebraStripes"
    }

    func savePreferences() {
        let d = UserDefaults.standard
        d.set(captureQuality.rawValue, forKey: PrefKey.captureQuality)
        d.set(aspectRatio.rawValue, forKey: PrefKey.aspectRatio)
        d.set(gridStyle.rawValue, forKey: PrefKey.gridStyle)
        d.set(frameStyle.rawValue, forKey: PrefKey.frameStyle)
        d.set(filmDateStampEnabled, forKey: PrefKey.filmDateStamp)
        d.set(videoResolution.rawValue, forKey: PrefKey.videoResolution)
        d.set(videoFPS.rawValue, forKey: PrefKey.videoFPS)
        d.set(stabilizationEnabled, forKey: PrefKey.stabilization)
        d.set(logViewLUTEnabled, forKey: PrefKey.logViewLUT)
        d.set(aiDirector.isEnabled, forKey: PrefKey.aiEnabled)
        d.set(portraitLensStyle.rawValue, forKey: PrefKey.portraitLens)
        d.set(portraitAperture, forKey: PrefKey.portraitAperture)
        d.set(volumeShutterEnabled, forKey: PrefKey.volumeShutter)
        d.set(mirrorFrontCamera, forKey: PrefKey.mirrorFront)
        d.set(isProMode, forKey: PrefKey.isProMode)
        d.set(zebraStripesEnabled, forKey: PrefKey.zebraStripes)
    }

    func loadPreferences() {
        let d = UserDefaults.standard
        if let raw = d.string(forKey: PrefKey.captureQuality), let val = CaptureQuality(rawValue: raw) {
            captureQuality = val
        }
        if let raw = d.string(forKey: PrefKey.aspectRatio), let val = AspectRatioOption(rawValue: raw) {
            aspectRatio = val
        }
        if let raw = d.string(forKey: PrefKey.gridStyle), let val = GridStyle(rawValue: raw) {
            gridStyle = val
        }
        if let raw = d.string(forKey: PrefKey.frameStyle), let val = FrameStyle(rawValue: raw) {
            frameStyle = val
        }
        if d.object(forKey: PrefKey.filmDateStamp) != nil {
            filmDateStampEnabled = d.bool(forKey: PrefKey.filmDateStamp)
        }
        if let raw = d.string(forKey: PrefKey.videoResolution), let val = VideoResolution(rawValue: raw) {
            videoResolution = val
        }
        let fpsRaw = d.integer(forKey: PrefKey.videoFPS)
        if fpsRaw != 0, let val = VideoFrameRate(rawValue: fpsRaw) {
            videoFPS = val
        }
        if d.object(forKey: PrefKey.stabilization) != nil {
            stabilizationEnabled = d.bool(forKey: PrefKey.stabilization)
        }
        if d.object(forKey: PrefKey.logViewLUT) != nil {
            logViewLUTEnabled = d.bool(forKey: PrefKey.logViewLUT)
        }
        if d.object(forKey: PrefKey.aiEnabled) != nil {
            aiDirector.isEnabled = d.bool(forKey: PrefKey.aiEnabled)
        }
        if let raw = d.string(forKey: PrefKey.portraitLens), let val = PortraitLensStyle(rawValue: raw) {
            portraitLensStyle = val
        }
        if d.object(forKey: PrefKey.portraitAperture) != nil {
            let ap = d.double(forKey: PrefKey.portraitAperture)
            portraitAperture = max(1.2, min(8.0, ap))
        }
        if d.object(forKey: PrefKey.volumeShutter) != nil {
            volumeShutterEnabled = d.bool(forKey: PrefKey.volumeShutter)
        }
        if d.object(forKey: PrefKey.mirrorFront) != nil {
            mirrorFrontCamera = d.bool(forKey: PrefKey.mirrorFront)
        }
        if d.object(forKey: PrefKey.isProMode) != nil {
            isProMode = d.bool(forKey: PrefKey.isProMode)
        }
        if d.object(forKey: PrefKey.zebraStripes) != nil {
            zebraStripesEnabled = d.bool(forKey: PrefKey.zebraStripes)
        }
    }

    func resetAllSettingsToDefaults() {
        captureQuality = .heif48
        aspectRatio = .ratio4x3
        gridStyle = .thirds
        frameStyle = .none
        filmDateStampEnabled = false
        videoResolution = .uhd4K
        videoFPS = .fps30
        stabilizationEnabled = true
        logViewLUTEnabled = true
        aiDirector.isEnabled = true
        portraitLensStyle = .noctilux
        portraitAperture = 1.8
        volumeShutterEnabled = true
        mirrorFrontCamera = true
        isProMode = false
        zebraStripesEnabled = false
        toneStyle.reset()
        filmLook = FilmLook()
        setEVBias(0.0)
        syncRenderState()
        savePreferences()
    }

    // MARK: - Lifecycle

    func start() {
        checkPermissionsAndConfigure()
        updateMotionMonitoring()
    }

    func stop() {
        motionManager.stopDeviceMotionUpdates()
        if isTorchOn { setTorch(false) }
        sessionQueue.async { [weak self] in
            if self?.session.isRunning == true {
                self?.session.stopRunning()
            }
        }
    }

    func syncRenderState() {
        stateLock.lock()
        renderLUT = activeParsedLUT
        renderLUTIntensity = lutIntensity
        renderToneStyle = toneStyle
        renderFilmLook = filmLook
        renderFocusPeaking = focusPeakingEnabled && isManualFocus && isProMode
        renderZebraStripes = zebraStripesEnabled && isProMode
        renderCompareOriginal = isComparingOriginal
        renderProMode = isProMode
        renderLogProfile = logProfile
        renderLogViewLUT = logViewLUTEnabled
        renderHardwareAppleLog = isHardwareAppleLogActive
        renderIsPortrait = (captureMode == .portrait)
        renderPortraitAperture = portraitAperture
        renderPortraitStyle = portraitLensStyle
        stateLock.unlock()
    }

    // MARK: - v3.0 Flagship Quick Controls (Torch, Cinematic OIS, Date Stamp, Mirror Selfie)

    func toggleTorch() {
        setTorch(!isTorchOn)
    }

    private func setTorch(_ on: Bool) {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.currentDevice, device.hasTorch else {
                DispatchQueue.main.async { self?.showToast("Camera trước không hỗ trợ đèn trợ sáng") }
                return
            }
            do {
                try device.lockForConfiguration()
                if on && device.isTorchModeSupported(.on) {
                    try device.setTorchModeOn(level: 0.75)
                } else {
                    device.torchMode = .off
                }
                device.unlockForConfiguration()
                DispatchQueue.main.async {
                    self.isTorchOn = on
                    self.showToast(on ? "Đèn trợ sáng: BẬT" : "Đèn trợ sáng: TẮT")
                }
            } catch {}
        }
    }

    func toggleStabilization() {
        stabilizationEnabled.toggle()
        applyVideoStabilization()
        showToast(stabilizationEnabled ? "Chống rung điện ảnh 4K: BẬT" : "Chống rung điện ảnh: TẮT")
    }

    func toggleMirrorFrontCamera() {
        mirrorFrontCamera.toggle()
        savePreferences()
        sessionQueue.async { [weak self] in
            guard let self, self.isUsingFrontCamera else { return }
            if let conn = self.videoOutput.connection(with: .video), conn.isVideoMirroringSupported {
                conn.automaticallyAdjustsVideoMirroring = false
                conn.isVideoMirrored = self.mirrorFrontCamera
            }
            if let dConn = self.depthOutput.connection(with: .depthData), dConn.isVideoMirroringSupported {
                dConn.automaticallyAdjustsVideoMirroring = false
                dConn.isVideoMirrored = self.mirrorFrontCamera
            }
        }
        showToast(mirrorFrontCamera ? "Ảnh Selfie: Đúng chiều như gương (BẬT)" : "Ảnh Selfie: Chiều ngược thật (TẮT)")
    }

    private func applyVideoStabilization() {
        let enabled = stabilizationEnabled
        let isVideo = (captureMode == .video)
        sessionQueue.async { [weak self] in
            guard let self, let conn = self.videoOutput.connection(with: .video),
                  conn.isVideoStabilizationSupported else { return }
            // Use zero-lag hardware `.standard` / `.cinematic` OIS (avoids 30-frame buffer stutter on 4K!)
            if enabled && isVideo {
                conn.preferredVideoStabilizationMode = .standard
            } else {
                conn.preferredVideoStabilizationMode = .off
            }
        }
    }

    private func updateActiveLogCubes() {
        activeLogEncoderCube = lutLibrary.parsedBundleCube(named: logProfile.encoderCubeFile)
        activeDeLogCube = lutLibrary.parsedBundleCube(named: logProfile.delogCubeFile)
        reconfigureSessionFormat()
        syncRenderState()
    }

    // MARK: - 4K / FPS / 8 Cinema Log Profiles Reconfiguration

    func setCaptureMode(_ mode: CaptureMode) {
        guard !isRecordingVideo, captureMode != mode else { return }
        captureMode = mode
        if mode == .portrait {
            selectedGenre = .portrait
            // Snap to a hardware-depth-supported Portrait lens (24mm 1x, 48mm 2x, or 77mm 3x)
            // so iPhone 15 Pro LiDAR + Stereo Depth & native CIDepthBlurEffect ALWAYS engage!
            if !isUsingFrontCamera && focalLength != .mm24 && focalLength != .mm48 && focalLength != .mm77 {
                focalLength = .mm48
                displayZoom = FocalLengthOption.mm48.relativeZoomFrom1x
            }
            showToast("Chân dung LiDAR • \(portraitLensStyle.rawValue) f/\(String(format: "%.1f", portraitAperture))")
        } else {
            portraitEngine.reset()
            portraitSubjectDetected = false
            portraitHardwareDepthActive = false
        }
        syncRenderState()
        reconfigureSessionFormat()
    }

    func cyclePortraitLensStyle() {
        let all = PortraitLensStyle.allCases
        if let idx = all.firstIndex(of: portraitLensStyle) {
            portraitLensStyle = all[(idx + 1) % all.count]
            showToast("\(portraitLensStyle.rawValue): \(portraitLensStyle.subtitle)")
        }
    }

    func cycleVideoResolution() {
        guard !isRecordingVideo else { return }
        videoResolution = (videoResolution == .uhd4K) ? .hd1080 : .uhd4K
        if captureMode == .video {
            reconfigureSessionFormat()
        }
        showToast("Video: \(videoResolution.rawValue) • \(videoFPS.label)")
    }

    func cycleVideoFPS() {
        guard !isRecordingVideo else { return }
        let all = VideoFrameRate.allCases
        if let idx = all.firstIndex(of: videoFPS) {
            videoFPS = all[(idx + 1) % all.count]
        }
        if captureMode == .video {
            reconfigureSessionFormat()
        }
        showToast("Tốc độ khung hình: \(videoFPS.label)")
    }

    func selectLogProfile(_ profile: CinemaLogProfile) {
        guard !isRecordingVideo else { return }
        logProfile = profile
        showToast(profile == .off ? "Đã tắt chế độ Log (Màu chuẩn)" : "\(profile.rawValue): \(profile.subtitle)")
    }

    private func reconfigureSessionFormat() {
        let mode = captureMode
        let res = videoResolution
        let fps = videoFPS
        let wantHardwareAppleLog = (logProfile == .appleLog)

        sessionQueue.async { [weak self] in
            guard let self, let device = self.currentDevice else { return }

            self.session.beginConfiguration()

            if mode == .portrait, let depthFormat = self.findBestDepthCapableFormat(for: device) {
                // CRITICAL iPhone 15 Pro Fix:
                // `.photo` preset forces the 48MP format whose `supportedDepthDataFormats` is EMPTY []!
                // Switching to `.inputPriority` + selecting a depth-capable 4:3 format unlocks TRUE
                // iPhone 15 Pro LiDAR + Stereo / TrueDepth live streaming AND native `CIDepthBlurEffect`!
                self.session.sessionPreset = .inputPriority
                do {
                    try device.lockForConfiguration()
                    device.activeFormat = depthFormat
                    self.selectBestHardwareDepthFormat(for: device)
                    if device.activeFormat.supportedColorSpaces.contains(.P3_D65) {
                        device.activeColorSpace = .P3_D65
                    } else {
                        device.activeColorSpace = .sRGB
                    }
                    device.activeVideoMinFrameDuration = .invalid
                    device.activeVideoMaxFrameDuration = .invalid
                    device.unlockForConfiguration()
                } catch {}

                if let maxDims = depthFormat.supportedMaxPhotoDimensions.max(by: {
                    ($0.width * $0.height) < ($1.width * $1.height)
                }) {
                    self.photoOutput.maxPhotoDimensions = maxDims
                }

                if self.photoOutput.isAppleProRAWSupported {
                    self.photoOutput.isAppleProRAWEnabled = false
                }
                let enableDepth = self.photoOutput.isDepthDataDeliverySupported
                self.photoOutput.isDepthDataDeliveryEnabled = enableDepth
                self.photoOutput.isPortraitEffectsMatteDeliveryEnabled = enableDepth && self.photoOutput.isPortraitEffectsMatteDeliverySupported
                if enableDepth {
                    self.photoOutput.enabledSemanticSegmentationMatteTypes = self.photoOutput.availableSemanticSegmentationMatteTypes
                } else {
                    self.photoOutput.enabledSemanticSegmentationMatteTypes = []
                }
                self.configureDepthConnection(enabled: true, mirrored: self.isUsingFrontCamera && self.mirrorFrontCamera)
                self.session.commitConfiguration()

                DispatchQueue.main.async {
                    self.isHardwareAppleLogActive = false
                    self.syncRenderState()
                }
            } else {
                // Standard Photo (48MP / ProRAW) or 4K 24/30/60fps Video: turn depth OFF for max sharpness & 0% lag
                self.photoOutput.isDepthDataDeliveryEnabled = false
                self.photoOutput.isPortraitEffectsMatteDeliveryEnabled = false
                self.photoOutput.enabledSemanticSegmentationMatteTypes = []
                self.configureDepthConnection(enabled: false, mirrored: false)

                let targetPreset: AVCaptureSession.Preset
                if mode == .photo || mode == .portrait {
                    targetPreset = .photo
                } else if res == .uhd4K, self.session.canSetSessionPreset(.hd4K3840x2160) {
                    targetPreset = .hd4K3840x2160
                } else {
                    targetPreset = .hd1920x1080
                }

                if self.session.sessionPreset != targetPreset, self.session.canSetSessionPreset(targetPreset) {
                    self.session.sessionPreset = targetPreset
                }
                if let maxDims = device.activeFormat.supportedMaxPhotoDimensions.max(by: {
                    ($0.width * $0.height) < ($1.width * $1.height)
                }) {
                    self.photoOutput.maxPhotoDimensions = maxDims
                }
                if self.photoOutput.isAppleProRAWSupported {
                    self.photoOutput.isAppleProRAWEnabled = (mode == .photo)
                }
                self.session.commitConfiguration()

                var hwAppleLog = false
                do {
                    try device.lockForConfiguration()

                    // Enable native iPhone 15 Pro hardware Apple Log ONLY when Apple Log profile is chosen & supported
                    if wantHardwareAppleLog, device.activeFormat.supportedColorSpaces.contains(.appleLog) {
                        device.activeColorSpace = .appleLog
                        hwAppleLog = true
                    } else if device.activeFormat.supportedColorSpaces.contains(.P3_D65) {
                        device.activeColorSpace = .P3_D65
                    } else {
                        device.activeColorSpace = .sRGB
                    }

                    if mode == .video,
                       let range = device.activeFormat.videoSupportedFrameRateRanges.max(by: { $0.maxFrameRate < $1.maxFrameRate }) {
                        let clampedFPS = min(Double(fps.rawValue), range.maxFrameRate)
                        let safeFPS = max(range.minFrameRate, clampedFPS)
                        let dur = CMTime(value: 1, timescale: CMTimeScale(round(safeFPS)))
                        device.activeVideoMinFrameDuration = dur
                        device.activeVideoMaxFrameDuration = dur
                    } else {
                        device.activeVideoMinFrameDuration = .invalid
                        device.activeVideoMaxFrameDuration = .invalid
                    }

                    device.unlockForConfiguration()
                } catch {}

                DispatchQueue.main.async {
                    self.isHardwareAppleLogActive = hwAppleLog
                    self.syncRenderState()
                }
            }

            if !self.isUsingFrontCamera {
                self.applyFocalLength(self.focalLength)
            }
            self.applyVideoStabilization()
        }
    }

    /// Finds the optimal 4:3 hardware depth-capable format (LiDAR/Stereo on rear Triple Camera, TrueDepth on front).
    private func findBestDepthCapableFormat(for device: AVCaptureDevice) -> AVCaptureDevice.Format? {
        let candidates = device.formats.filter { fmt in
            guard !fmt.supportedDepthDataFormats.isEmpty else { return false }
            let dims = CMVideoFormatDescriptionGetDimensions(fmt.formatDescription)
            let aspect = Double(dims.width) / max(1.0, Double(dims.height))
            return dims.width >= 1280 && abs(aspect - (4.0 / 3.0)) < 0.08
        }
        let pool = candidates.isEmpty ? device.formats.filter { !$0.supportedDepthDataFormats.isEmpty } : candidates
        return pool.max { a, b in
            let aDepthW = a.supportedDepthDataFormats.map { CMVideoFormatDescriptionGetDimensions($0.formatDescription).width }.max() ?? 0
            let bDepthW = b.supportedDepthDataFormats.map { CMVideoFormatDescriptionGetDimensions($0.formatDescription).width }.max() ?? 0
            if aDepthW != bDepthW { return aDepthW < bDepthW }
            let aVid = CMVideoFormatDescriptionGetDimensions(a.formatDescription)
            let bVid = CMVideoFormatDescriptionGetDimensions(b.formatDescription)
            return (aVid.width * aVid.height) < (bVid.width * bVid.height)
        }
    }

    private func updateActiveLUT() {
        let preset = selectedLUT
        if preset.fileName == nil {
            activeParsedLUT = nil
            syncRenderState()
            return
        }
        lutQueue.async { [weak self] in
            guard let self else { return }
            let parsed = self.lutLibrary.parsedLUT(for: preset)
            self.stateLock.lock()
            // Guard against race if user tapped another LUT quickly
            if self.selectedLUT.id == preset.id {
                self.activeParsedLUT = parsed
                self.renderLUT = parsed
            }
            self.stateLock.unlock()
        }
    }

    // MARK: - Permissions & Session Setup

    private func checkPermissionsAndConfigure() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            DispatchQueue.main.async { self.isAuthorized = true }
            configureSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    self.isAuthorized = granted
                    self.permissionDenied = !granted
                }
                if granted {
                    self.configureSession()
                }
            }
        default:
            DispatchQueue.main.async {
                self.isAuthorized = false
                self.permissionDenied = true
            }
        }

        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] status in
            if status == .authorized || status == .limited {
                self?.loadLatestLibraryThumbnail()
            }
        }

        // Ensure microphone access is requested cleanly so 4K/1080p video audio records without failing AVAssetWriter
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                if granted {
                    self?.attachAudioInputIfNeeded()
                }
            }
        }
    }

    private func attachAudioInputIfNeeded() {
        sessionQueue.async { [weak self] in
            guard let self, !self.hasAudioInput,
                  let mic = AVCaptureDevice.default(for: .audio),
                  let micInput = try? AVCaptureDeviceInput(device: mic) else { return }
            self.session.beginConfiguration()
            if self.session.canAddInput(micInput) {
                self.session.addInput(micInput)
                self.audioOutput.setSampleBufferDelegate(self, queue: self.audioQueue)
                if self.session.canAddOutput(self.audioOutput) {
                    self.session.addOutput(self.audioOutput)
                    self.hasAudioInput = true
                }
            }
            self.session.commitConfiguration()
        }
    }

    private func loadLatestLibraryThumbnail() {
        let opts = PHFetchOptions()
        opts.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        opts.fetchLimit = 1
        let res = PHAsset.fetchAssets(with: opts)
        guard let latest = res.firstObject else { return }
        let reqOpts = PHImageRequestOptions()
        reqOpts.deliveryMode = .opportunistic
        reqOpts.resizeMode = .fast
        PHImageManager.default().requestImage(
            for: latest,
            targetSize: CGSize(width: 180, height: 180),
            contentMode: .aspectFill,
            options: reqOpts
        ) { [weak self] img, _ in
            if let img {
                DispatchQueue.main.async {
                    if self?.lastCapturedThumbnail == nil {
                        self?.lastCapturedThumbnail = img
                    }
                }
            }
        }
    }

    private func configureSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            guard self.videoInput == nil else {
                if !self.session.isRunning { self.session.startRunning() }
                return
            }

            self.session.beginConfiguration()
            self.session.sessionPreset = .photo

            guard let device = self.discoverBestCamera(front: false),
                  let input = try? AVCaptureDeviceInput(device: device),
                  self.session.canAddInput(input) else {
                self.session.commitConfiguration()
                return
            }

            self.session.addInput(input)
            self.videoInput = input
            self.currentDevice = device
            self.configureZoomFactors(for: device)

            // Video Data Output (60fps Metal LUT Preview)
            self.videoOutput.alwaysDiscardsLateVideoFrames = true
            self.videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
            self.videoOutput.setSampleBufferDelegate(self, queue: self.videoQueue)
            if self.session.canAddOutput(self.videoOutput) {
                self.session.addOutput(self.videoOutput)
            }
            if let conn = self.videoOutput.connection(with: .video) {
                if conn.isVideoRotationAngleSupported(90) {
                    conn.videoRotationAngle = 90
                }
            }

            // Depth Data Output (True Hardware LiDAR / Stereo / TrueDepth live streaming in Portrait Mode!)
            self.depthOutput.isFilteringEnabled = true
            self.depthOutput.alwaysDiscardsLateDepthData = true
            self.depthOutput.setDelegate(self, callbackQueue: self.depthOutputQueue)
            if self.session.canAddOutput(self.depthOutput) {
                self.session.addOutput(self.depthOutput)
            }
            self.configureDepthConnection(enabled: false, mirrored: false)

            // Audio Input & Output (for LUT Video Recording)
            if let mic = AVCaptureDevice.default(for: .audio),
               let micInput = try? AVCaptureDeviceInput(device: mic),
               self.session.canAddInput(micInput) {
                self.session.addInput(micInput)
                self.audioOutput.setSampleBufferDelegate(self, queue: self.audioQueue)
                if self.session.canAddOutput(self.audioOutput) {
                    self.session.addOutput(self.audioOutput)
                    self.hasAudioInput = true
                }
            }

            // Photo Output (48MP + Apple ProRAW)
            if self.session.canAddOutput(self.photoOutput) {
                self.session.addOutput(self.photoOutput)
            }
            if let maxDims = device.activeFormat.supportedMaxPhotoDimensions.max(by: {
                ($0.width * $0.height) < ($1.width * $1.height)
            }) {
                self.photoOutput.maxPhotoDimensions = maxDims
            }
            self.photoOutput.maxPhotoQualityPrioritization = .quality

            let supportsProRAW = self.photoOutput.isAppleProRAWSupported
            if supportsProRAW {
                self.photoOutput.isAppleProRAWEnabled = true
            }

            // Keep Hardware Depth OFF by default (enabled automatically ONLY when entering CHÂN DUNG mode)
            self.photoOutput.isDepthDataDeliveryEnabled = false
            self.photoOutput.isPortraitEffectsMatteDeliveryEnabled = false

            self.session.commitConfiguration()
            self.session.startRunning()

            DispatchQueue.main.async {
                self.isProRAWSupported = supportsProRAW
                self.minISO = device.activeFormat.minISO
                self.maxISO = min(device.activeFormat.maxISO, 6400)
                self.isoValue = max(self.minISO, min(100, self.maxISO))
            }

            // Set default 24mm (1x)
            self.applyFocalLength(.mm24)
        }
    }

    private func discoverBestCamera(front: Bool) -> AVCaptureDevice? {
        if front {
            return AVCaptureDevice.default(.builtInTrueDepthCamera, for: .video, position: .front)
                ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
        }
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera],
            mediaType: .video,
            position: .back
        )
        return discovery.devices.first
    }

    private func configureZoomFactors(for device: AVCaptureDevice) {
        if device.deviceType == .builtInTripleCamera || device.deviceType == .builtInDualWideCamera {
            base1xZoomFactor = CGFloat(device.virtualDeviceSwitchOverVideoZoomFactors.first?.doubleValue ?? 2.0)
        } else {
            base1xZoomFactor = 1.0
        }
    }

    // MARK: - Camera Switch (Front / Back)

    func flipCamera() {
        let nextFront = !isUsingFrontCamera
        sessionQueue.async { [weak self] in
            guard let self, let newDevice = self.discoverBestCamera(front: nextFront),
                  let newInput = try? AVCaptureDeviceInput(device: newDevice) else { return }

            self.session.beginConfiguration()
            if let oldInput = self.videoInput {
                self.session.removeInput(oldInput)
            }
            if self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.videoInput = newInput
                self.currentDevice = newDevice
                self.configureZoomFactors(for: newDevice)
            }
            if let conn = self.videoOutput.connection(with: .video) {
                if conn.isVideoRotationAngleSupported(90) {
                    conn.videoRotationAngle = 90
                }
                if conn.isVideoMirroringSupported {
                    conn.automaticallyAdjustsVideoMirroring = false
                    conn.isVideoMirrored = nextFront && self.mirrorFrontCamera
                }
            }
            if self.captureMode == .portrait, let depthFormat = self.findBestDepthCapableFormat(for: newDevice) {
                self.session.sessionPreset = .inputPriority
                do {
                    try newDevice.lockForConfiguration()
                    newDevice.activeFormat = depthFormat
                    self.selectBestHardwareDepthFormat(for: newDevice)
                    newDevice.unlockForConfiguration()
                } catch {}
                if let maxDims = depthFormat.supportedMaxPhotoDimensions.max(by: {
                    ($0.width * $0.height) < ($1.width * $1.height)
                }) {
                    self.photoOutput.maxPhotoDimensions = maxDims
                }
            }
            let wantDepthOnFlip = (self.captureMode == .portrait && self.photoOutput.isDepthDataDeliverySupported)
            self.photoOutput.isDepthDataDeliveryEnabled = wantDepthOnFlip
            self.photoOutput.isPortraitEffectsMatteDeliveryEnabled = wantDepthOnFlip && self.photoOutput.isPortraitEffectsMatteDeliverySupported
            self.photoOutput.enabledSemanticSegmentationMatteTypes = wantDepthOnFlip ? self.photoOutput.availableSemanticSegmentationMatteTypes : []
            self.configureDepthConnection(enabled: self.captureMode == .portrait, mirrored: nextFront && self.mirrorFrontCamera)
            self.session.commitConfiguration()

            DispatchQueue.main.async {
                self.isUsingFrontCamera = nextFront
                self.isTorchOn = false
                self.focalLength = .mm24
                self.displayZoom = 1.0
                self.minISO = newDevice.activeFormat.minISO
                self.maxISO = min(newDevice.activeFormat.maxISO, 6400)
            }
            if !nextFront {
                self.applyFocalLength(.mm24)
            }
            self.applyVideoStabilization()
        }
    }

    // MARK: - Focal Length & Coalesced 120Hz Swipe/Pinch Zoom

    var displayMillimeters: Int {
        // Exact optical labels at prime detents, smooth continuous interpolation everywhere else
        if abs(displayZoom - 0.5) < 0.02 { return 13 }
        if abs(displayZoom - 1.0) < 0.02 { return 24 }
        if abs(displayZoom - 1.167) < 0.02 { return 28 }
        if abs(displayZoom - 1.458) < 0.02 { return 35 }
        if abs(displayZoom - 2.0) < 0.03 { return 48 }
        if abs(displayZoom - 3.0) < 0.04 { return 77 }
        return max(13, Int(round(24.0 * displayZoom)))
    }

    func setFocalLength(_ option: FocalLengthOption) {
        focalLength = option
        displayZoom = option.relativeZoomFrom1x
        sessionQueue.async { [weak self] in
            self?.applyFocalLength(option)
        }
    }

    private func applyFocalLength(_ option: FocalLengthOption) {
        guard let device = currentDevice, !isUsingFrontCamera else { return }
        var targetZoom = max(
            device.minAvailableVideoZoomFactor,
            min(device.maxAvailableVideoZoomFactor, base1xZoomFactor * CGFloat(option.relativeZoomFrom1x))
        )

        // CRITICAL: In Portrait Mode, snap to the EXACT hardware zoom factor from
        // `supportedVideoZoomFactorsForDepthDataDelivery` so LiDAR/Stereo Depth NEVER drops out!
        if captureMode == .portrait {
            let depthZooms = device.activeFormat.supportedVideoZoomFactorsForDepthDataDelivery
            if !depthZooms.isEmpty,
               let exact = depthZooms.min(by: { abs($0 - targetZoom) < abs($1 - targetZoom) }) {
                targetZoom = exact
            }
        }

        do {
            try device.lockForConfiguration()
            if captureMode == .portrait {
                if device.isRampingVideoZoom { device.cancelVideoZoomRamp() }
                device.videoZoomFactor = targetZoom
            } else {
                device.ramp(toVideoZoomFactor: targetZoom, withRate: 6.5)
            }
            device.unlockForConfiguration()
        } catch {}
    }

    /// Coalesced continuous zoom called at 60/120Hz during 1-thumb ruler swipe or 2-finger pinch.
    /// Never builds up a queue backlog on `sessionQueue` -> 0ms thumb latency!
    func setContinuousDisplayZoom(_ newDisplayZoom: Double) {
        // Keep Portrait Mode locked to exact LiDAR Depth zoom factors (1x / 2x / 3x)
        guard captureMode != .portrait else { return }
        let clamped = max(0.5, min(10.0, newDisplayZoom))
        if abs(displayZoom - clamped) > 0.002 {
            displayZoom = clamped
        }

        // Keep nearest preset highlighted for EXIF & UI sync
        var nearest: FocalLengthOption = .mm24
        var bestDiff = Double.greatestFiniteMagnitude
        for opt in FocalLengthOption.allCases {
            let d = abs(log2(clamped) - log2(opt.relativeZoomFrom1x))
            if d < bestDiff {
                bestDiff = d
                nearest = opt
            }
        }
        if focalLength != nearest {
            focalLength = nearest
        }

        zoomLock.lock()
        pendingContinuousZoom = clamped
        let shouldDispatch = !isDrainingZoom
        if shouldDispatch {
            isDrainingZoom = true
        }
        zoomLock.unlock()

        guard shouldDispatch else { return }

        sessionQueue.async { [weak self] in
            self?.drainContinuousZoomOnSessionQueue()
        }
    }

    private func drainContinuousZoomOnSessionQueue() {
        while true {
            zoomLock.lock()
            guard let targetDisplay = pendingContinuousZoom else {
                isDrainingZoom = false
                zoomLock.unlock()
                return
            }
            pendingContinuousZoom = nil
            zoomLock.unlock()

            guard let device = currentDevice, !isUsingFrontCamera else { continue }
            let rawFactor = base1xZoomFactor * CGFloat(targetDisplay)
            let clampedHardware = max(
                device.minAvailableVideoZoomFactor,
                min(min(device.maxAvailableVideoZoomFactor, base1xZoomFactor * 10.0), rawFactor)
            )
            do {
                try device.lockForConfiguration()
                if device.isRampingVideoZoom {
                    device.cancelVideoZoomRamp()
                }
                device.videoZoomFactor = clampedHardware
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func pinchZoom(scale: CGFloat, baseDisplayZoom: Double) {
        setContinuousDisplayZoom(baseDisplayZoom * Double(scale))
    }

    var currentZoomFactor: CGFloat {
        currentDevice?.videoZoomFactor ?? 1.0
    }

    /// Aligns AVCaptureDepthDataOutput connection orientation & mirroring with live video preview.
    private func configureDepthConnection(enabled: Bool, mirrored: Bool) {
        guard let conn = depthOutput.connection(with: .depthData) else { return }
        conn.isEnabled = enabled
        if conn.isVideoRotationAngleSupported(90) {
            conn.videoRotationAngle = 90
        }
        if conn.isVideoMirroringSupported {
            conn.automaticallyAdjustsVideoMirroring = false
            conn.isVideoMirrored = mirrored
        }
    }

    /// Selects the highest-resolution hardware Disparity (preferred) or Depth format supported by the active device format.
    private func selectBestHardwareDepthFormat(for device: AVCaptureDevice) {
        let supported = device.activeFormat.supportedDepthDataFormats
        guard !supported.isEmpty else { return }
        let preferredDisparity = supported
            .filter {
                let sub = CMFormatDescriptionGetMediaSubType($0.formatDescription)
                return sub == kCVPixelFormatType_DisparityFloat16 || sub == kCVPixelFormatType_DisparityFloat32
            }
            .max {
                CMVideoFormatDescriptionGetDimensions($0.formatDescription).width
                    < CMVideoFormatDescriptionGetDimensions($1.formatDescription).width
            }
        let best = preferredDisparity ?? supported.max {
            CMVideoFormatDescriptionGetDimensions($0.formatDescription).width
                < CMVideoFormatDescriptionGetDimensions($1.formatDescription).width
        }
        if let best {
            device.activeDepthDataFormat = best
        }
    }

    // MARK: - Tap to Focus & Exposure

    func focusAt(normalizedPoint: CGPoint, lockAEAF: Bool = false) {
        // Sync physical Portrait depth plane to the exact tapped subject in viewfinder!
        let viewfinderTopLeft = CGPoint(x: 1.0 - normalizedPoint.y, y: normalizedPoint.x)
        portraitEngine.setManualFocusPoint(viewfinderTopLeft: viewfinderTopLeft)

        DispatchQueue.main.async {
            self.focusIndicatorPoint = normalizedPoint
            self.isAEAFSecured = lockAEAF
            self.isManualFocus = false
            self.syncRenderState()
        }

        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = normalizedPoint
                    device.focusMode = lockAEAF ? .autoFocus : .continuousAutoFocus
                }
                if device.isExposurePointOfInterestSupported && !(self?.isManualExposure ?? false) {
                    device.exposurePointOfInterest = normalizedPoint
                    device.exposureMode = lockAEAF ? .autoExpose : .continuousAutoExposure
                }
                device.unlockForConfiguration()
            } catch {}
        }

        if !lockAEAF {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
                if self?.isAEAFSecured == false {
                    self?.focusIndicatorPoint = nil
                }
            }
        }
    }

    // MARK: - Pro Manual Controls

    func setEVBias(_ value: Double) {
        evBias = max(-2.0, min(2.0, value))
        isManualExposure = false
        sessionQueue.async { [weak self] in
            guard let self, let device = self.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                if device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                }
                let clamped = max(device.minExposureTargetBias, min(device.maxExposureTargetBias, Float(self.evBias)))
                device.setExposureTargetBias(clamped)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func setManualISO(_ iso: Float) {
        let clamped = max(minISO, min(maxISO, iso))
        isoValue = clamped
        isManualExposure = true
        applyCustomExposure()
    }

    func setManualShutter(_ seconds: Double) {
        shutterSpeedSeconds = max(1.0 / 4000.0, min(0.5, seconds))
        isManualExposure = true
        applyCustomExposure()
    }

    func resetAutoExposure() {
        isManualExposure = false
        evBias = 0.0
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                if device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                }
                device.setExposureTargetBias(0)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    private func applyCustomExposure() {
        let iso = isoValue
        let durationSec = shutterSpeedSeconds
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            let minDur = CMTimeGetSeconds(device.activeFormat.minExposureDuration)
            let maxDur = min(CMTimeGetSeconds(device.activeFormat.maxExposureDuration), 0.5)
            let clampedDur = max(minDur, min(maxDur, durationSec))
            let cmDuration = CMTimeMakeWithSeconds(clampedDur, preferredTimescale: 1_000_000)
            let clampedISO = max(device.activeFormat.minISO, min(device.activeFormat.maxISO, iso))
            do {
                try device.lockForConfiguration()
                device.setExposureModeCustom(duration: cmDuration, iso: clampedISO)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func setManualKelvin(_ kelvin: Float) {
        wbKelvin = max(2500, min(8500, kelvin))
        isManualWB = true
        let k = wbKelvin
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            let tempTint = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(temperature: k, tint: 0)
            var gains = device.deviceWhiteBalanceGains(for: tempTint)
            let maxGain = device.maxWhiteBalanceGain
            gains.redGain = max(1.0, min(maxGain, gains.redGain))
            gains.greenGain = max(1.0, min(maxGain, gains.greenGain))
            gains.blueGain = max(1.0, min(maxGain, gains.blueGain))
            do {
                try device.lockForConfiguration()
                device.setWhiteBalanceModeLocked(with: gains)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func resetAutoWB() {
        isManualWB = false
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                    device.whiteBalanceMode = .continuousAutoWhiteBalance
                }
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func setManualFocus(_ position: Float) {
        lensPosition = max(0.0, min(1.0, position))
        isManualFocus = true
        syncRenderState()
        let pos = lensPosition
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                device.setFocusModeLocked(lensPosition: pos)
                device.unlockForConfiguration()
            } catch {}
        }
    }

    func resetAutoFocus() {
        isManualFocus = false
        syncRenderState()
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusMode = .continuousAutoFocus
                }
                device.unlockForConfiguration()
            } catch {}
        }
    }

    // MARK: - Recipes

    func applyRecipe(_ recipe: CameraRecipe) {
        if let preset = lutLibrary.presets.first(where: { $0.id == recipe.lutID }) {
            selectedLUT = preset
        } else {
            selectedLUT = .none
        }
        lutIntensity = recipe.lutIntensity
        toneStyle = recipe.toneStyle
        filmLook = recipe.filmLook
        setEVBias(recipe.evBias)
        syncRenderState()
        showToast("Đã áp công thức: \(recipe.name)")
    }

    func saveCurrentAsRecipe(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let recipe = CameraRecipe(
            id: UUID(),
            name: trimmed,
            lutID: selectedLUT.id,
            lutIntensity: lutIntensity,
            toneStyle: toneStyle,
            filmLook: filmLook,
            evBias: evBias
        )
        lutLibrary.saveRecipe(recipe)
        showToast("Đã lưu công thức: \(trimmed)")
    }

    // MARK: - Video Recording (Real-Time LUT Baked HEVC)

    func toggleVideoRecording() {
        if isRecordingVideo {
            stopVideoRecording()
        } else {
            startVideoRecording()
        }
    }

    private func startVideoRecording() {
        let targetSize: CGSize = {
            if lastFrameSize.width >= 720 && lastFrameSize.height >= 720 {
                return lastFrameSize
            }
            return videoResolution.targetPortraitSize
        }()
        let is4K = (videoResolution == .uhd4K)
        let isLog = (logProfile != .off)
        let fps = videoFPS.rawValue

        // Fetch hardware-matched audio encoding settings directly from AVCaptureAudioDataOutput
        // so mono/stereo iPhone mic samples NEVER cause AVAssetWriter to fail!
        let recAudioSettings: [String: Any]? = {
            guard hasAudioInput,
                  AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
                return nil
            }
            return audioOutput.recommendedAudioSettingsForAssetWriter(writingTo: .mov)
        }()

        isRecordingVideo = true
        recordingSeconds = 0
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()

        videoRecorder.startRecording(
            width: Int(targetSize.width),
            height: Int(targetSize.height),
            fps: fps,
            is4K: is4K,
            isLogMode: isLog,
            recommendedAudioSettings: recAudioSettings,
            onError: { [weak self] msg in
                self?.recordingTimer?.invalidate()
                self?.recordingTimer = nil
                self?.isRecordingVideo = false
                self?.showToast(msg)
            }
        )

        recordingTimer?.invalidate()
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.recordingSeconds += 1
        }
    }

    private func stopVideoRecording() {
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecordingVideo = false
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        let logBadge = logProfile != .off ? logProfile.rawValue : selectedLUT.name
        let summaryLabel = "\(videoResolution.rawValue) \(videoFPS.label) • \(logBadge)"

        videoRecorder.stopRecording(label: summaryLabel) { [weak self] success, message in
            self?.showToast(message)
            if success {
                self?.loadLatestLibraryThumbnail()
            }
        }
    }

    var formattedRecordingTime: String {
        let mins = recordingSeconds / 60
        let secs = recordingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    // MARK: - Photo Capture (Instant LUT Bake + Optional 48MP / Apple ProRAW)

    func triggerCapture() {
        if captureMode == .video {
            toggleVideoRecording()
            return
        }
        guard !isCapturing else { return }
        if timerMode == .off {
            capturePhotoNow()
        } else {
            countdownRemaining = timerMode.rawValue
            captureTimer?.invalidate()
            captureTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
                guard let self else {
                    timer.invalidate()
                    return
                }
                if self.countdownRemaining > 1 {
                    self.countdownRemaining -= 1
                } else {
                    timer.invalidate()
                    self.countdownRemaining = 0
                    self.capturePhotoNow()
                }
            }
        }
    }

    private func capturePhotoNow() {
        DispatchQueue.main.async {
            self.isCapturing = true
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
        }

        let quality = captureQuality
        let flash = flashMode
        let isFront = isUsingFrontCamera
        let wantMirror = mirrorFrontCamera

        sessionQueue.async { [weak self] in
            guard let self else { return }

            let settings: AVCapturePhotoSettings
            if quality == .proRAW,
               self.photoOutput.isAppleProRAWEnabled,
               let rawFormat = self.photoOutput.availableRawPhotoPixelFormatTypes.first(where: {
                   AVCapturePhotoOutput.isAppleProRAWPixelFormat($0)
               }) {
                let processedFormat = [AVVideoCodecKey: AVVideoCodecType.hevc]
                settings = AVCapturePhotoSettings(rawPixelFormatType: rawFormat, processedFormat: processedFormat)
            } else if self.photoOutput.availablePhotoCodecTypes.contains(.hevc) {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
            } else {
                settings = AVCapturePhotoSettings()
            }

            if self.photoOutput.supportedFlashModes.contains(flash) {
                settings.flashMode = flash
            }

            // Enable True Hardware LiDAR/Depth Map + Portrait Hair Matte ONLY when active device format supports it
            let wantHardwareDepth = (
                self.captureMode == .portrait
                && quality != .proRAW
                && self.photoOutput.isDepthDataDeliveryEnabled
                && self.currentDevice?.activeDepthDataFormat != nil
            )
            if wantHardwareDepth {
                let supported = self.currentDevice?.activeFormat.supportedMaxPhotoDimensions ?? []
                if let safe12MP = supported.filter({ $0.width <= 4032 && $0.height <= 3024 }).max(by: { ($0.width * $0.height) < ($1.width * $1.height) }) {
                    settings.maxPhotoDimensions = safe12MP
                }
                settings.isDepthDataDeliveryEnabled = true
                settings.embedsDepthDataInPhoto = true
                if self.photoOutput.isPortraitEffectsMatteDeliveryEnabled {
                    settings.isPortraitEffectsMatteDeliveryEnabled = true
                    settings.embedsPortraitEffectsMatteInPhoto = true
                }
                if !self.photoOutput.enabledSemanticSegmentationMatteTypes.isEmpty {
                    settings.enabledSemanticSegmentationMatteTypes = self.photoOutput.enabledSemanticSegmentationMatteTypes
                    settings.embedsSemanticSegmentationMattesInPhoto = true
                }
            } else if quality == .heif48 || quality == .proRAW {
                settings.maxPhotoDimensions = self.photoOutput.maxPhotoDimensions
            } else {
                let supported = self.currentDevice?.activeFormat.supportedMaxPhotoDimensions ?? []
                if let safe12MP = supported.filter({ $0.width <= 4032 && $0.height <= 3024 }).max(by: { ($0.width * $0.height) < ($1.width * $1.height) }) {
                    settings.maxPhotoDimensions = safe12MP
                }
            }
            // `.speed` for 12MP instant snap, `.balanced` for Portrait/48MP (cuts ISP delay dramatically!)
            settings.photoQualityPrioritization = (quality == .heif12 && self.captureMode != .portrait) ? .speed : .balanced

            if let conn = self.photoOutput.connection(with: .video) {
                if conn.isVideoRotationAngleSupported(90) {
                    conn.videoRotationAngle = 90
                }
                if conn.isVideoMirroringSupported {
                    conn.automaticallyAdjustsVideoMirroring = false
                    conn.isVideoMirrored = isFront && wantMirror
                }
            }

            self.pendingRawData = nil
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    // MARK: - Horizon Level (CoreMotion — ONLY runs when PRO mode is active!)

    private func updateMotionMonitoring() {
        if isProMode {
            guard motionManager.isDeviceMotionAvailable, !motionManager.isDeviceMotionActive else { return }
            motionManager.deviceMotionUpdateInterval = 1.0 / 15.0
            motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
                guard let self, let gravity = motion?.gravity else { return }
                let angle = atan2(gravity.x, -gravity.y) * 180.0 / .pi
                if abs(angle - self.proTelemetry.rollAngleDegrees) > 0.25 {
                    self.proTelemetry.rollAngleDegrees = angle
                }
            }
        } else if motionManager.isDeviceMotionActive {
            motionManager.stopDeviceMotionUpdates()
        }
    }

    func showToast(_ message: String) {
        DispatchQueue.main.async {
            self.statusToast = message
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
                if self?.statusToast == message {
                    self?.statusToast = nil
                }
            }
        }
    }
}

// MARK: - Live Video & Audio Frame Processing (60fps Metal + LUT Video Writer)

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        if output === audioOutput {
            if isRecordingVideo {
                videoRecorder.appendAudioSample(sampleBuffer)
            }
            return
        }

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let fullInputImage = CIImage(cvPixelBuffer: pixelBuffer)
        let fullExtent = fullInputImage.extent
        lastFrameSize = fullExtent.size

        stateLock.lock()
        let lut = renderLUT
        let intensity = renderLUTIntensity
        let tone = renderToneStyle
        let film = renderFilmLook
        let peaking = renderFocusPeaking
        let zebra = renderZebraStripes
        let compareOrig = renderCompareOriginal
        let pro = renderProMode
        let profile = renderLogProfile
        let viewLUT = renderLogViewLUT
        let hwAppleLog = renderHardwareAppleLog
        let isPortrait = renderIsPortrait
        let fStop = renderPortraitAperture
        let lensStyle = renderPortraitStyle
        let logEncoder = activeLogEncoderCube
        let delogCube = activeDeLogCube
        stateLock.unlock()

        let recordingNow = isRecordingVideo

        // Downscale preview buffer to crisp Retina ~960px width (10x fewer pixels than 12MP!)
        // so live 60fps viewfinder runs effortlessly cool & smooth on GPU!
        let previewScale = min(1.0, 960.0 / max(fullExtent.width, 1.0))
        let previewSource = previewScale < 0.99
            ? fullInputImage.transformed(by: CGAffineTransform(scaleX: previewScale, y: previewScale))
            : fullInputImage

        if isPortrait && !compareOrig {
            portraitEngine.updateTrackedFaceRect(aiDirector.trackedFaceRect)
            portraitEngine.updateLiveMaskAsync(from: pixelBuffer) { [weak self] detected, isHW in
                self?.portraitSubjectDetected = detected
                self?.portraitHardwareDepthActive = isHW
            }
        }

        // Non-blocking on-device Neural Engine AI Director (Scene + LUT Advisor + Face Framing Coach)
        if !recordingNow {
            aiDirector.analyzeLiveFrame(pixelBuffer: pixelBuffer, isPortraitMode: isPortrait)
        }

        let liveBokehClosure: ((CIImage) -> CIImage)? = (isPortrait && !compareOrig)
            ? { [weak self] img in
                self?.portraitEngine.applyLivePortraitBokeh(to: img, fStop: fStop, style: lensStyle) ?? img
            }
            : nil

        let previewImage: CIImage

        if compareOrig && !recordingNow {
            // Hold-to-Compare: show untouched raw sensor preview instantly!
            previewImage = previewSource
        } else if profile == .off {
            previewImage = pipeline.process(
                image: previewSource,
                lut: lut,
                lutIntensity: intensity,
                toneStyle: tone,
                filmLook: film,
                preBokehTransform: liveBokehClosure,
                logEncoderCube: nil,
                showFocusPeaking: peaking,
                showZebraStripes: zebra
            )
            if recordingNow {
                let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                let needsGrading = (lut != nil && intensity > 0.005) || !tone.isNeutral || !film.isNeutral
                if needsGrading {
                    let recordImage = pipeline.process(
                        image: fullInputImage,
                        lut: lut,
                        lutIntensity: intensity,
                        toneStyle: tone,
                        filmLook: film,
                        preBokehTransform: nil,
                        logEncoderCube: nil,
                        showFocusPeaking: false,
                        showZebraStripes: false
                    )
                    videoRecorder.appendVideoFrame(rawBuffer: nil, gradedImage: recordImage, timestamp: pts)
                } else {
                    // Zero-copy raw buffer direct path — 0% GPU overhead at 4K 60fps!
                    videoRecorder.appendVideoFrame(rawBuffer: pixelBuffer, gradedImage: nil, timestamp: pts)
                }
            }
        } else {
            if viewLUT {
                let baseRec709 = (profile == .appleLog && hwAppleLog)
                    ? pipeline.applyExactCube(previewSource, cube: delogCube)
                    : previewSource
                previewImage = pipeline.process(
                    image: baseRec709,
                    lut: lut,
                    lutIntensity: intensity,
                    toneStyle: tone,
                    filmLook: film,
                    logEncoderCube: nil,
                    showFocusPeaking: peaking,
                    showZebraStripes: zebra
                )
            } else {
                let flatPreview = (profile == .appleLog && hwAppleLog)
                    ? previewSource
                    : pipeline.applyExactCube(previewSource, cube: logEncoder)
                previewImage = (peaking || zebra)
                    ? pipeline.process(
                        image: flatPreview,
                        lut: nil,
                        lutIntensity: 0,
                        toneStyle: ToneStyle(),
                        filmLook: FilmLook(),
                        logEncoderCube: nil,
                        showFocusPeaking: peaking,
                        showZebraStripes: zebra
                    )
                    : flatPreview
            }

            if recordingNow {
                let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                if profile == .appleLog && hwAppleLog {
                    videoRecorder.appendVideoFrame(rawBuffer: pixelBuffer, gradedImage: nil, timestamp: pts)
                } else {
                    let flatFull = pipeline.applyExactCube(fullInputImage, cube: logEncoder)
                    videoRecorder.appendVideoFrame(rawBuffer: nil, gradedImage: flatFull, timestamp: pts)
                }
            }
        }

        // Renders directly to CAMetalLayer on videoQueue — ZERO main-thread dispatch!
        onFrameRendered?(previewImage)

        // ONLY compute Histogram & update live telemetry when PRO mode is actually open!
        if pro {
            frameCounter += 1
            if frameCounter % 15 == 0 {
                let bins = pipeline.computeHistogram(from: previewImage)
                let iso = Int(currentDevice?.iso ?? 100)
                let dur = CMTimeGetSeconds(currentDevice?.exposureDuration ?? CMTime(value: 1, timescale: 120))
                let shutterText = dur > 0 ? (dur >= 0.5 ? String(format: "%.1fs", dur) : "1/\(max(1, Int(round(1.0 / dur))))") : "Auto"

                DispatchQueue.main.async { [weak self] in
                    guard let tel = self?.proTelemetry else { return }
                    if tel.liveISO != iso { tel.liveISO = iso }
                    if tel.liveShutterLabel != shutterText { tel.liveShutterLabel = shutterText }
                    tel.histogramBins = bins
                }
            }
        }
    }
}

// MARK: - Photo Capture Delegate (Instant Bake & Save to Photos)

extension CameraManager: AVCapturePhotoCaptureDelegate {
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error {
            DispatchQueue.main.async {
                self.isCapturing = false
                self.showToast("Lỗi chụp ảnh: \(error.localizedDescription)")
            }
            return
        }

        if photo.isRawPhoto {
            pendingRawData = photo.fileDataRepresentation()
            return
        }

        guard let fileData = photo.fileDataRepresentation(),
              let ciRaw = CIImage(data: fileData, options: [.applyOrientationProperty: true]) else {
            DispatchQueue.main.async { self.isCapturing = false }
            return
        }

        stateLock.lock()
        let lut = renderLUT
        let intensity = renderLUTIntensity
        let tone = renderToneStyle
        let film = renderFilmLook
        let profile = renderLogProfile
        let isPortrait = renderIsPortrait
        let fStop = renderPortraitAperture
        let lensStyle = renderPortraitStyle
        let logEncoder = activeLogEncoderCube
        stateLock.unlock()

        let aspect = aspectRatio
        let activeFrame = frameStyle
        let wantDateStamp = filmDateStampEnabled
        let rawBackup = pendingRawData
        let focalText = "\(displayMillimeters)mm"
        let apertureText: String = {
            if isPortrait {
                return String(format: "f/%.1f", fStop)
            }
            switch focalLength {
            case .mm13: return "f/2.2"
            case .mm77: return "f/2.8"
            default: return "f/1.78"
            }
        }()
        let isoNum = Int(currentDevice?.iso ?? 100)
        let dur = CMTimeGetSeconds(currentDevice?.exposureDuration ?? CMTime(value: 1, timescale: 120))
        let shutterText = dur > 0 ? (dur >= 0.5 ? String(format: "%.1fs", dur) : "1/\(max(1, Int(round(1.0 / dur))))") : "1/120"
        let lutTitle = (profile != .off) ? profile.rawValue : selectedLUT.name

        let capturedDepth = photo.depthData
        let capturedMatte = photo.portraitEffectsMatte
        let focusBox = portraitEngine.activeFocusRectCoreImage()

        // Release shutter IMMEDIATELY so user can keep shooting without waiting for HEIF encode / Photos write!
        DispatchQueue.main.async {
            self.isCapturing = false
        }

        photoSaveQueue.async { [weak self] in
            guard let self else { return }
            let captureBokehClosure: ((CIImage) -> CIImage)? = isPortrait
                ? { img in
                    self.portraitEngine.renderCapturedPortraitBokeh(
                        image: img,
                        photoFileData: fileData,
                        capturedDepthData: capturedDepth,
                        portraitMatte: capturedMatte,
                        ciContext: self.pipeline.captureCIContext,
                        focusRectNormalized: focusBox,
                        fStop: fStop,
                        style: lensStyle
                    )
                }
                : nil

            // Zero-latency direct bypass: if Original color & no bokeh/tone/film/crop/frame/date,
            // save Apple's hardware HEIF directly in ~30ms without re-encoding a single pixel!
            let needsProcessing = isPortrait
                || (profile != .off)
                || (lut != nil && intensity > 0.005)
                || !tone.isNeutral
                || !film.isNeutral
                || aspect != .ratio4x3

            var encodedData: Data
            var smallThumb: UIImage?

            if !needsProcessing {
                encodedData = fileData
                smallThumb = self.pipeline.makeFastThumbnail(from: ciRaw, maxSide: 180)
            } else {
                let baked = self.pipeline.process(
                    image: ciRaw,
                    lut: lut,
                    lutIntensity: intensity,
                    toneStyle: tone,
                    filmLook: film,
                    preBokehTransform: captureBokehClosure,
                    logEncoderCube: profile != .off ? logEncoder : nil,
                    showFocusPeaking: false,
                    cropAspect: aspect
                )
                smallThumb = self.pipeline.makeFastThumbnail(from: baked, maxSide: 180)
                guard let encoded = self.pipeline.encodeHEIFOrJPEG(from: baked) else {
                    return
                }
                encodedData = encoded
            }

            // ONLY decode to UIImage when user explicitly turned on Date Stamp or EXIF Frame!
            if wantDateStamp || activeFrame != .none {
                var workUI = UIImage(data: encodedData)
                if wantDateStamp, let baseUI = workUI {
                    let stamped = FrameRenderer.applyFilmDateStamp(to: baseUI)
                    if let jpegStamped = stamped.jpegData(compressionQuality: 0.92) {
                        encodedData = jpegStamped
                        workUI = stamped
                    }
                }
                if activeFrame != .none, let baseUIImage = workUI {
                    let formatter = DateFormatter()
                    formatter.dateFormat = "yyyy.MM.dd"
                    let exif = PhotoExifMetadata(
                        focalLength: focalText,
                        aperture: apertureText,
                        shutter: shutterText,
                        iso: isoNum,
                        lutName: lutTitle,
                        dateString: formatter.string(from: Date())
                    )
                    let framed = FrameRenderer.apply(frame: activeFrame, to: baseUIImage, exif: exif)
                    if let jpegFramed = framed.jpegData(compressionQuality: 0.92) {
                        encodedData = jpegFramed
                        workUI = framed
                    }
                }
                if let finalUI = workUI {
                    let maxSide: CGFloat = 180
                    let ratio = min(maxSide / max(finalUI.size.width, 1), maxSide / max(finalUI.size.height, 1))
                    let sz = CGSize(width: max(1, finalUI.size.width * ratio), height: max(1, finalUI.size.height * ratio))
                    smallThumb = UIGraphicsImageRenderer(size: sz).image { _ in
                        finalUI.draw(in: CGRect(origin: .zero, size: sz))
                    }
                }
            }

            // Update thumbnail right away before Photos disk flush completes
            if let fastThumb = smallThumb {
                DispatchQueue.main.async {
                    self.lastCapturedThumbnail = fastThumb
                }
            }

            var createdLocalID: String?
            PHPhotoLibrary.shared().performChanges {
                let req = PHAssetCreationRequest.forAsset()
                req.addResource(with: .photo, data: encodedData, options: nil)
                createdLocalID = req.placeholderForCreatedAsset?.localIdentifier
                if let rawBackup {
                    let rawOpts = PHAssetResourceCreationOptions()
                    rawOpts.shouldMoveFile = false
                    let rawReq = PHAssetCreationRequest.forAsset()
                    rawReq.addResource(with: .photo, data: rawBackup, options: rawOpts)
                }
            } completionHandler: { success, _ in
                DispatchQueue.main.async {
                    if let id = createdLocalID {
                        self.recentAssetIDs.insert(id, at: 0)
                    }
                    if success {
                        self.showToast(rawBackup != nil ? "Đã lưu ảnh LUT + ProRAW" : "Đã lưu ảnh \(self.selectedLUT.name)")
                    } else {
                        self.showToast("Cần cấp quyền Thư viện Ảnh để lưu")
                    }
                }
            }
        }
    }
}

// MARK: - Live Hardware LiDAR / Stereo / TrueDepth Streaming Delegate

extension CameraManager: AVCaptureDepthDataOutputDelegate {
    func depthDataOutput(
        _ output: AVCaptureDepthDataOutput,
        didOutput depthData: AVDepthData,
        timestamp: CMTime,
        connection: AVCaptureConnection
    ) {
        stateLock.lock()
        let isPortrait = renderIsPortrait
        let fStop = renderPortraitAperture
        let compareOrig = renderCompareOriginal
        stateLock.unlock()

        guard isPortrait && !compareOrig else { return }

        portraitEngine.updateLiveDepth(depthData, fStop: fStop) { [weak self] detected, isHW in
            self?.portraitSubjectDetected = detected
            self?.portraitHardwareDepthActive = isHW
        }
    }
}
