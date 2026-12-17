import AVFoundation
import MediaPlayer
import UIKit

/// Enables hardware Volume Up / Volume Down buttons as a real physical camera shutter
/// without interrupting background music or showing the system volume HUD.
final class VolumeButtonHandler {
    var isEnabled = true
    var onShutterPressed: (() -> Void)?

    private var volumeObservation: NSKeyValueObservation?
    private var hiddenVolumeView: MPVolumeView?
    private var lastTriggerTime: CFTimeInterval = 0
    private var isResettingVolume = false
    private var savedVolume: Float = 0.5

    func start() {
        guard volumeObservation == nil else { return }

        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetooth])
            try audioSession.setActive(true)
        } catch {}

        savedVolume = min(max(audioSession.outputVolume, 0.15), 0.85)

        // Attach an offscreen MPVolumeView so the system volume HUD stays hidden
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let volView = MPVolumeView(frame: CGRect(x: -2000, y: -2000, width: 1, height: 1))
            volView.alpha = 0.01
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let window = windowScene.windows.first {
                window.addSubview(volView)
            }
            self.hiddenVolumeView = volView
        }

        volumeObservation = audioSession.observe(\.outputVolume, options: [.new, .old]) { [weak self] _, change in
            guard let self, self.isEnabled, !self.isResettingVolume else { return }
            guard let newVal = change.newValue, let oldVal = change.oldValue, abs(newVal - oldVal) > 0.001 else {
                return
            }

            let now = CACurrentMediaTime()
            guard (now - self.lastTriggerTime) > 0.35 else { return }
            self.lastTriggerTime = now

            // Keep volume off 0.0 / 1.0 limits so consecutive presses always register
            let restoreTarget = min(max(oldVal, 0.15), 0.85)
            self.restoreVolumeSilently(to: restoreTarget)

            DispatchQueue.main.async {
                self.onShutterPressed?()
            }
        }
    }

    func stop() {
        volumeObservation?.invalidate()
        volumeObservation = nil
        DispatchQueue.main.async { [weak self] in
            self?.hiddenVolumeView?.removeFromSuperview()
            self?.hiddenVolumeView = nil
        }
    }

    private func restoreVolumeSilently(to value: Float) {
        DispatchQueue.main.async { [weak self] in
            guard let self, let slider = self.hiddenVolumeView?.subviews.compactMap({ $0 as? UISlider }).first else {
                return
            }
            self.isResettingVolume = true
            slider.value = value
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                self.isResettingVolume = false
            }
        }
    }
}
