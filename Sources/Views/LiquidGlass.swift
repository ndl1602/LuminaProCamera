import SwiftUI

// MARK: - Zero-Latency Optical Liquid Glass Design System (Locked 120Hz over 60fps Metal Viewfinder)
// Important iOS 26/27 Architecture Rule:
// Placing live `.glassEffect()` CABackdropLayer passes OVER a 60fps CAMetalLayer causes WindowServer
// GPU readback stalls whenever panels open/close (e.g. Quick Tools `•••`).
// Therefore:
// - `.nativeLiquidGlass()` is reserved for static chrome OUTSIDE the live Metal viewfinder (e.g. Shutter Ring).
// - `.liquidGlass()` / `.liquidGlassPanel()` / `.fastGlassCard()` render zero-readback specular
//   obsidian optical glass with 0ms open/close latency at locked 120Hz ProMotion!

struct NativeLiquidGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = 999

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: shape)
        } else {
            content.modifier(LiquidGlassCapsuleModifier(active: false, tint: .white, cornerRadius: cornerRadius))
        }
    }
}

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
                            colors: [tint.opacity(0.98), tint.opacity(0.80)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                } else {
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.14, green: 0.15, blue: 0.19).opacity(0.82),
                                Color(red: 0.08, green: 0.09, blue: 0.12).opacity(0.76)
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
                        colors: active
                            ? [Color.white.opacity(0.85), tint.opacity(0.35), Color.white.opacity(0.40)]
                            : [Color.white.opacity(0.36), Color.white.opacity(0.08), Color.white.opacity(0.20)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: active ? 1.1 : 0.85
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
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.12, green: 0.13, blue: 0.17).opacity(0.90),
                            Color(red: 0.06, green: 0.07, blue: 0.10).opacity(0.88)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.42),
                            Color.white.opacity(0.09),
                            Color.white.opacity(0.22)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.95
                )
            }
            .shadow(color: .black.opacity(0.42), radius: 14, x: 0, y: 6)
    }
}

/// Zero-offscreen-pass optical glass card tailored for 120Hz ProMotion scrolling in 210-LUT strips.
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
                            : [Color.white.opacity(0.34), Color.white.opacity(0.07), Color.white.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: active ? 1.15 : 0.8
                )
            }
    }
}

extension View {
    func nativeLiquidGlass(cornerRadius: CGFloat = 999) -> some View {
        modifier(NativeLiquidGlassModifier(cornerRadius: cornerRadius))
    }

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
