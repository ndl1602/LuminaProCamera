import SwiftUI

// MARK: - High-Performance 120Hz ProMotion Liquid Glass Design System
// Uses real UIVisualEffectView (.ultraThinMaterial) ONLY on outer floating docks (max 4 on screen),
// and zero-blur specular optical glass on inner buttons & scrolling LazyHStack cells for 0ms lag!

struct LiquidGlassCapsuleModifier: ViewModifier {
    var active: Bool = false
    var tint: Color = Color(hex: "#FFD60A")
    var cornerRadius: CGFloat = 999

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                if active {
                    shape.fill(
                        LinearGradient(
                            colors: [
                                tint.opacity(0.95),
                                tint.opacity(0.76)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                } else {
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.15),
                                Color.white.opacity(0.06)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .overlay {
                // Crisp Liquid Glass specular rim refraction (zero offscreen blur pass!)
                shape.strokeBorder(
                    LinearGradient(
                        colors: active
                            ? [Color.white.opacity(0.80), tint.opacity(0.40), Color.white.opacity(0.35)]
                            : [Color.white.opacity(0.38), Color.white.opacity(0.08), Color.white.opacity(0.20)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: active ? 1.1 : 0.8
                )
            }
    }
}

struct LiquidGlassPanelModifier: ViewModifier {
    var cornerRadius: CGFloat = 22

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.09),
                                Color.black.opacity(0.35)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.42),
                            Color.white.opacity(0.08),
                            Color.white.opacity(0.20)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
            }
    }
}

extension View {
    func liquidGlass(active: Bool = false, tint: Color = Color(hex: "#FFD60A"), cornerRadius: CGFloat = 999) -> some View {
        modifier(LiquidGlassCapsuleModifier(active: active, tint: tint, cornerRadius: cornerRadius))
    }

    func liquidGlassPanel(cornerRadius: CGFloat = 22) -> some View {
        modifier(LiquidGlassPanelModifier(cornerRadius: cornerRadius))
    }
}
