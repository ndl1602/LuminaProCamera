import Foundation
import SwiftUI

// MARK: - 3D LUT Preset

struct LUTPreset: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let subtitle: String
    let category: String
    let fileName: String? // nil means "Original / None"
    let isBuiltIn: Bool
    let accentHex: String

    var accentColor: Color {
        Color(hex: accentHex)
    }

    static let none = LUTPreset(
        id: "none",
        name: "Original",
        subtitle: "Trung thực",
        category: "Standard",
        fileName: nil,
        isBuiltIn: true,
        accentHex: "#FFFFFF"
    )
}

// MARK: - Tone & Color Pad (iPhone 16/17/18 Pro Max Photographic Styles Inspired)

struct ToneStyle: Codable, Equatable {
    /// -1.0 (Deep Moody) ... 0.0 (Neutral) ... +1.0 (Bright Airy)
    var tone: Double = 0.0
    /// -1.0 (Muted/Desaturated) ... 0.0 (Neutral) ... +1.0 (Rich Vibrant)
    var color: Double = 0.0
    /// -1.0 (Cool Cinema) ... 0.0 (Neutral) ... +1.0 (Warm Golden)
    var warmth: Double = 0.0

    var isNeutral: Bool {
        abs(tone) < 0.01 && abs(color) < 0.01 && abs(warmth) < 0.01
    }

    mutating func reset() {
        tone = 0.0
        color = 0.0
        warmth = 0.0
    }
}

// MARK: - Optical Film Effects

struct FilmLook: Codable, Equatable {
    /// 0.0 ... 1.0
    var grain: Double = 0.0
    /// 0.0 ... 1.0 (Halation / Highlight Bloom)
    var bloom: Double = 0.0
    /// 0.0 ... 1.0
    var vignette: Double = 0.0

    var isNeutral: Bool {
        grain < 0.01 && bloom < 0.01 && vignette < 0.01
    }
}

// MARK: - Saved Instant Camera Recipe

struct CameraRecipe: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var lutID: String
    var lutIntensity: Double
    var toneStyle: ToneStyle
    var filmLook: FilmLook
    var evBias: Double

    static let defaults: [CameraRecipe] = [
        CameraRecipe(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            name: "Fuji Street",
            lutID: "fuji_classic_chrome",
            lutIntensity: 0.90,
            toneStyle: ToneStyle(tone: -0.10, color: 0.05, warmth: 0.08),
            filmLook: FilmLook(grain: 0.18, bloom: 0.12, vignette: 0.15),
            evBias: -0.3
        ),
        CameraRecipe(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            name: "Portra Golden",
            lutID: "kodak_portra_400",
            lutIntensity: 0.85,
            toneStyle: ToneStyle(tone: 0.12, color: 0.10, warmth: 0.22),
            filmLook: FilmLook(grain: 0.15, bloom: 0.22, vignette: 0.10),
            evBias: 0.3
        ),
        CameraRecipe(
            id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            name: "Leica B&W",
            lutID: "leica_monochrome",
            lutIntensity: 1.0,
            toneStyle: ToneStyle(tone: -0.18, color: 0.0, warmth: 0.0),
            filmLook: FilmLook(grain: 0.28, bloom: 0.10, vignette: 0.30),
            evBias: -0.3
        ),
        CameraRecipe(
            id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            name: "Night Cinema",
            lutID: "cine_teal_orange",
            lutIntensity: 0.85,
            toneStyle: ToneStyle(tone: -0.12, color: 0.15, warmth: -0.05),
            filmLook: FilmLook(grain: 0.12, bloom: 0.35, vignette: 0.22),
            evBias: -0.5
        ),
        CameraRecipe(
            id: UUID(uuidString: "55555555-5555-5555-5555-555555555555")!,
            name: "Đà Lạt Sương",
            lutID: "dalat_misty_pine",
            lutIntensity: 0.90,
            toneStyle: ToneStyle(tone: -0.06, color: 0.05, warmth: -0.08),
            filmLook: FilmLook(grain: 0.14, bloom: 0.20, vignette: 0.18),
            evBias: -0.2
        ),
        CameraRecipe(
            id: UUID(uuidString: "66666666-6666-6666-6666-666666666666")!,
            name: "Seoul Chân Dung",
            lutID: "seoul_soft_portrait",
            lutIntensity: 0.85,
            toneStyle: ToneStyle(tone: 0.14, color: 0.04, warmth: 0.06),
            filmLook: FilmLook(grain: 0.08, bloom: 0.18, vignette: 0.08),
            evBias: 0.3
        )
    ]
}

// MARK: - Focal Length (iPhone 15 Pro Optical + Virtual Lenses)

enum FocalLengthOption: String, CaseIterable, Identifiable {
    case mm13 = "13"
    case mm24 = "24"
    case mm28 = "28"
    case mm35 = "35"
    case mm48 = "48"
    case mm77 = "77"

    var id: String { rawValue }

    var label: String { "\(rawValue)mm" }

    /// Multiplier relative to the 1x (24mm) wide lens
    var relativeZoomFrom1x: Double {
        switch self {
        case .mm13: return 0.5
        case .mm24: return 1.0
        case .mm28: return 1.167
        case .mm35: return 1.458
        case .mm48: return 2.0
        case .mm77: return 3.0
        }
    }
}

// MARK: - Capture & Framing Options

enum AspectRatioOption: String, CaseIterable, Identifiable {
    case ratio4x3 = "4:3"
    case ratio16x9 = "16:9"
    case ratio3x2 = "3:2"
    case ratio1x1 = "1:1"

    var id: String { rawValue }

    /// Width / Height in portrait orientation
    var portraitAspect: CGFloat {
        switch self {
        case .ratio4x3: return 3.0 / 4.0
        case .ratio16x9: return 9.0 / 16.0
        case .ratio3x2: return 2.0 / 3.0
        case .ratio1x1: return 1.0
        }
    }
}

enum CaptureMode: String, CaseIterable, Identifiable {
    case photo = "PHOTO"
    case video = "VIDEO"

    var id: String { rawValue }
}

enum FrameStyle: String, CaseIterable, Identifiable {
    case none = "No Frame"
    case leicaWhite = "Leica W"
    case leicaDark = "Leica B"
    case polaroid = "Polaroid"

    var id: String { rawValue }
}

struct PhotoExifMetadata {
    let focalLength: String
    let aperture: String
    let shutter: String
    let iso: Int
    let lutName: String
    let dateString: String
}

enum CaptureQuality: String, CaseIterable, Identifiable {
    case heif12 = "HEIF"
    case heif48 = "48MP"
    case proRAW = "RAW+"

    var id: String { rawValue }
}

enum GridStyle: String, CaseIterable {
    case off = "Off"
    case thirds = "3x3"
    case golden = "Phi"
}

enum TimerMode: Int, CaseIterable {
    case off = 0
    case three = 3
    case ten = 10

    var label: String {
        self == .off ? "Off" : "\(rawValue)s"
    }
}

enum ProDialParameter: String, CaseIterable, Identifiable {
    case ev = "EV"
    case iso = "ISO"
    case shutter = "SS"
    case kelvin = "WB"
    case focus = "MF"

    var id: String { rawValue }
}

// MARK: - Color Hex Helper

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (255, 255, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}
