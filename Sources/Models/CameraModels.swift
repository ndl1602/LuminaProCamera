import Foundation
import SwiftUI

// MARK: - LUT Genres (Vietnamese Categorized Photography Guides)

enum LUTCategory: String, CaseIterable, Identifiable, Codable {
    case all = "Tất cả"
    case portrait = "Chân dung"
    case sky = "Trời & Cảnh"
    case street = "Đường phố"
    case cafe = "Cafe & Food"
    case night = "Chụp đêm"
    case cinema = "Điện ảnh"
    case bw = "Đen trắng"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .all: return "sparkles"
        case .portrait: return "person.crop.circle"
        case .sky: return "cloud.sun.fill"
        case .street: return "building.2.fill"
        case .cafe: return "cup.and.saucer.fill"
        case .night: return "moon.stars.fill"
        case .cinema: return "film.fill"
        case .bw: return "circle.lefthalf.filled"
        }
    }

    var guideHint: String {
        switch self {
        case .all: return "29 bộ màu đầy đủ mọi thể loại + LUT tự nhập"
        case .portrait: return "Chụp người: tôn da mịn sáng, ngược nắng đẹp"
        case .sky: return "Chụp trời, mây, biển, du lịch & thiên nhiên"
        case .street: return "Chụp phố, kiến trúc & khoảnh khắc đời thường"
        case .cafe: return "Quán cafe đèn vàng, đồ ăn & góc sống ảo ấm áp"
        case .night: return "Đèn đường, bảng hiệu neon, bar & chụp tối"
        case .cinema: return "Quay 4K điện ảnh, Apple Log & chuyển Rec.709"
        case .bw: return "Đen trắng nghệ thuật, tương phản Leica & film hạt"
        }
    }
}

// MARK: - 3D LUT Preset

struct LUTPreset: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let subtitle: String
    let category: String
    let genre: LUTCategory
    let fileName: String? // nil means "Original / None"
    let isBuiltIn: Bool
    let accentHex: String

    var accentColor: Color {
        Color(hex: accentHex)
    }

    static let none = LUTPreset(
        id: "none",
        name: "Original",
        subtitle: "Màu gốc chuẩn",
        category: "Gốc",
        genre: .all,
        fileName: nil,
        isBuiltIn: true,
        accentHex: "#FFFFFF"
    )
}

// MARK: - Tone & Color Pad (iPhone 16/17/18 Pro Max Photographic Styles Inspired)

struct ToneStyle: Codable, Equatable {
    var tone: Double = 0.0
    var color: Double = 0.0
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
    var grain: Double = 0.0
    var bloom: Double = 0.0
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
            name: "Chân Dung Hàn (Da Mịn)",
            lutID: "seoul_soft_portrait",
            lutIntensity: 0.85,
            toneStyle: ToneStyle(tone: 0.14, color: 0.04, warmth: 0.06),
            filmLook: FilmLook(grain: 0.06, bloom: 0.18, vignette: 0.08),
            evBias: 0.3
        ),
        CameraRecipe(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            name: "Bầu Trời Nhật Trong Trẻo",
            lutID: "tokyo_airy_blue",
            lutIntensity: 0.90,
            toneStyle: ToneStyle(tone: 0.10, color: 0.12, warmth: -0.08),
            filmLook: FilmLook(grain: 0.05, bloom: 0.10, vignette: 0.05),
            evBias: 0.2
        ),
        CameraRecipe(
            id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            name: "Fuji Đường Phố",
            lutID: "fuji_classic_chrome",
            lutIntensity: 0.90,
            toneStyle: ToneStyle(tone: -0.10, color: 0.05, warmth: 0.08),
            filmLook: FilmLook(grain: 0.18, bloom: 0.12, vignette: 0.15),
            evBias: -0.3
        ),
        CameraRecipe(
            id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            name: "Cafe Nắng Hoàng Hôn",
            lutID: "cafe_warm_cozy",
            lutIntensity: 0.85,
            toneStyle: ToneStyle(tone: 0.05, color: 0.08, warmth: 0.18),
            filmLook: FilmLook(grain: 0.14, bloom: 0.24, vignette: 0.14),
            evBias: 0.0
        ),
        CameraRecipe(
            id: UUID(uuidString: "55555555-5555-5555-5555-555555555555")!,
            name: "Đà Lạt Sương Mù",
            lutID: "dalat_misty_pine",
            lutIntensity: 0.90,
            toneStyle: ToneStyle(tone: -0.06, color: 0.05, warmth: -0.08),
            filmLook: FilmLook(grain: 0.14, bloom: 0.20, vignette: 0.18),
            evBias: -0.2
        ),
        CameraRecipe(
            id: UUID(uuidString: "66666666-6666-6666-6666-666666666666")!,
            name: "Đêm Neon Điện Ảnh",
            lutID: "tokyo_night_800",
            lutIntensity: 0.88,
            toneStyle: ToneStyle(tone: -0.12, color: 0.14, warmth: -0.05),
            filmLook: FilmLook(grain: 0.12, bloom: 0.35, vignette: 0.22),
            evBias: -0.5
        ),
        CameraRecipe(
            id: UUID(uuidString: "77777777-7777-7777-7777-777777777777")!,
            name: "Leica Đen Trắng",
            lutID: "leica_monochrome",
            lutIntensity: 1.0,
            toneStyle: ToneStyle(tone: -0.18, color: 0.0, warmth: 0.0),
            filmLook: FilmLook(grain: 0.26, bloom: 0.10, vignette: 0.28),
            evBias: -0.3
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

// MARK: - Video 4K & Log Controls

enum VideoResolution: String, CaseIterable, Identifiable {
    case hd1080 = "1080p"
    case uhd4K = "4K"

    var id: String { rawValue }

    var targetPortraitSize: CGSize {
        switch self {
        case .hd1080: return CGSize(width: 1080, height: 1920)
        case .uhd4K: return CGSize(width: 2160, height: 3840)
        }
    }
}

enum VideoFrameRate: Int, CaseIterable, Identifiable {
    case fps24 = 24
    case fps30 = 30
    case fps60 = 60

    var id: Int { rawValue }
    var label: String { "\(rawValue)fps" }
}

enum LogColorMode: String, CaseIterable, Identifiable {
    case standardLUT = "STD"
    case logFlat = "LOG"
    case logMonitorLUT = "LOG+V"

    var id: String { rawValue }

    var descriptionText: String {
        switch self {
        case .standardLUT: return "Màu LUT ăn ngay (Standard)"
        case .logFlat: return "Ghi LOG phẳng gốc (Chuyên kéo màu)"
        case .logMonitorLUT: return "LOG + Xem trước LUT (Lưu file LOG gốc)"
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
