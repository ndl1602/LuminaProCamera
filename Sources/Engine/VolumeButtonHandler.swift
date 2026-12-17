import AVKit
import SwiftUI
import UIKit

/// Official Apple iOS 17.2+ hardware Volume Button shutter using `AVCaptureEventInteraction`.
/// - ZERO `AVAudioSession` KVO hacks!
/// - NEVER triggers false shutter/recording when switching PHOTO / CHÂN DUNG / VIDEO!
/// - ONLY fires when the user physically presses Volume Up or Volume Down.
struct HardwareShutterCaptureView: UIViewRepresentable {
    var isEnabled: Bool
    var onShutterPressed: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(isEnabled: isEnabled, onShutterPressed: onShutterPressed)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false

        if #available(iOS 17.2, *) {
            let interaction = AVCaptureEventInteraction { event in
                if event.phase == .ended {
                    context.coordinator.handlePhysicalPress()
                }
            }
            interaction.isEnabled = isEnabled
            view.addInteraction(interaction)
            context.coordinator.interaction = interaction
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.isEnabled = isEnabled
        context.coordinator.onShutterPressed = onShutterPressed
        if #available(iOS 17.2, *), let interaction = context.coordinator.interaction as? AVCaptureEventInteraction {
            interaction.isEnabled = isEnabled
        }
    }

    final class Coordinator {
        var isEnabled: Bool
        var onShutterPressed: () -> Void
        var interaction: AnyObject?
        private var lastTrigger: CFTimeInterval = 0

        init(isEnabled: Bool, onShutterPressed: @escaping () -> Void) {
            self.isEnabled = isEnabled
            self.onShutterPressed = onShutterPressed
        }

        func handlePhysicalPress() {
            guard isEnabled else { return }
            let now = CACurrentMediaTime()
            guard (now - lastTrigger) > 0.30 else { return }
            lastTrigger = now
            DispatchQueue.main.async {
                self.onShutterPressed()
            }
        }
    }
}
