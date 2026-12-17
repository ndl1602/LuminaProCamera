import SwiftUI

// MARK: - Native iOS 26 / iOS 27 Apple Liquid Glass Design System (Xcode 26 SDK)
// Uses genuine `.glassEffect(.regular.interactive(), in:)` with real-time GPU optical refraction,
// touch-point illumination, and bouncy physics on iOS 26/27 — plus an ultra-fast zero-pass
// `.fastGlassCard` variant for 120Hz scrolling inside 148-LUT LazyHStacks!

struct LiquidGlassCapsuleModifier: ViewModifier {
    var active: Bool = false
    var tint: Color = Color(hex: "#FFD60A")
    var cornerRadius: CGFloat = 999

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(iOS 26.0, *) {
            if active {
                content
                    .glassEffect(.regular.tint(tint.opacity(0.88)).interactive(), in: shape)
            } else {
                content
                    .glassEffect(.regular.interactive(), in: shape)
            }
        } else {
            fallbackBody(content, shape: shape)
        }
    }

    private func fallbackBody(_ content: Content, shape: RoundedRectangle) -> some View {
        content
            .background {
                if active {
                    shape.fill(
                        LinearGradient(
                            colors: [tint.opacity(0.95), tint.opacity(0.76)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                } else {
                    shape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.15), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .overlay {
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
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular, in: shape)
        } else {
            content
                .background {
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.09), Color.black.opacity(0.35)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    }
                }
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.42), Color.white.opacity(0.08), Color.white.opacity(0.20)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                }
        }
    }
}

/// Zero-offscreen-pass optical glass card tailored for 120Hz ProMotion scrolling in 148-LUT strips.
struct FastGlassCardModifier: ViewModifier {
    var active: Bool = false
    var tint: Color = .white
    var cornerRadius: CGFloat = 12

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                if active {
                    shape.fill(
                        LinearGradient(
                            colors: [tint.opacity(0.96), tint.opacity(0.82)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                } else {
                    shape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.14), Color.white.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: active
                            ? [Color.white.opacity(0.9), tint.opacity(0.4), Color.white.opacity(0.45)]
                            : [Color.white.opacity(0.36), Color.white.opacity(0.07), Color.white.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: active ? 1.15 : 0.8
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

    func fastGlassCard(active: Bool = false, tint: Color = .white, cornerRadius: CGFloat = 12) -> some View {
        modifier(FastGlassCardModifier(active: active, tint: tint, cornerRadius: cornerRadius))
    }
}
