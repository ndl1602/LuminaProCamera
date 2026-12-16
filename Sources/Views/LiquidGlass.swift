import SwiftUI

// MARK: - iOS Liquid Glass Optical Design System (NDLPro Cam)

struct LiquidGlassCapsuleModifier: ViewModifier {
    var active: Bool = false
    var tint: Color = .yellow
    var cornerRadius: CGFloat = 999

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    if active {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    tint.opacity(0.92),
                                    tint.opacity(0.72)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    } else {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.14),
                                    Color.white.opacity(0.04)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    }
                }
            }
            .overlay {
                // Signature Liquid Glass specular rim refraction
                shape.strokeBorder(
                    LinearGradient(
                        colors: active
                            ? [Color.white.opacity(0.75), tint.opacity(0.35), Color.white.opacity(0.35)]
                            : [Color.white.opacity(0.42), Color.white.opacity(0.08), Color.white.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: active ? 1.15 : 0.85
                )
            }
            .shadow(
                color: active ? tint.opacity(0.32) : Color.black.opacity(0.32),
                radius: active ? 8 : 6,
                x: 0,
                y: 3
            )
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
                                Color.white.opacity(0.11),
                                Color.black.opacity(0.38)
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
                            Color.white.opacity(0.44),
                            Color.white.opacity(0.09),
                            Color.white.opacity(0.20)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.95
                )
            }
            .shadow(color: Color.black.opacity(0.48), radius: 16, x: 0, y: 8)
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
