import Foundation
import SwiftUI

// MARK: - 12 LUT Genres (Vietnamese Categorized Photography Guides)

enum LUTCategory: String, CaseIterable, Identifiable, Codable {
    case all = "Tất cả"
    case portrait = "Chân dung"
    case vietnam = "Việt Nam"
    case sky = "Trời & Biển"
    case cameraBrand = "Hệ máy ảnh"
    case film = "Film & Y2K"
    case street = "Đường phố"
    case cafeWedding = "Cưới & Cafe"
    case night = "Chụp đêm"
    case cinema = "Điện ảnh"
    case bw = "Đen trắng"
    case delog = "De-Log"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .all: return "sparkles"
        case .portrait: return "person.crop.circle.fill"
        case .vietnam: return "leaf.fill"
        case .sky: return "cloud.sun.fill"
        case .cameraBrand: return "camera.aperture"
        case .film: return "camera.metering.matrix"
        case .street: return "building.2.fill"
        case .cafeWedding: return "cup.and.saucer.fill"
        case .night: return "moon.stars.fill"
        case .cinema: return "film.stack.fill"
        case .bw: return "circle.lefthalf.filled"
        case .delog: return "waveform.path.ecg"
        }
    }

    var guideHint: String {
        switch self {
        case .all: return "220 bộ màu đầy đủ mọi thể loại + LUT tự nhập"
        case .portrait: return "Chụp người: da trắng hồng, da sứ, ngược nắng, studio Hàn/Nhật"
        case .vietnam: return "Bản sắc Việt: Hà Nội, Sài Gòn, Đà Lạt, Hội An, Phú Quốc, Hà Giang"
        case .sky: return "Chụp trời mây xanh trong, biển ngọc, núi rừng & du lịch"
        case .cameraBrand: return "Giả lập Leica M11/Q3, Fuji X100VI, Hasselblad, Ricoh GR, Canon R5"
        case .film: return "Màu máy phim Kodak, Fuji, Contax T2, Digicam CCD 2005 & Flash 90s"
        case .street: return "Đường phố, OOTD thời trang & tạp chí Vogue, Kinfolk, Monocle"
        case .cafeWedding: return "Quán cafe đèn vàng, đồ ăn ngon mắt & ảnh cưới Hàn/Mỹ trong trẻo"
        case .night: return "Phố đêm đèn đường, neon, Douyin, Hong Kong 2046 & thiếu sáng"
        case .cinema: return "Màu phim rạp Hollywood: Kodak 2383, Wong Kar-wai, A24, Dune"
        case .bw: return "Đen trắng Leica Monochrom, Fuji Acros, Kodak Tri-X & Ilford HP5"
        case .delog: return "Chuyển file quay Apple Log, S-Log3, ARRI LogC4, C-Log3 về Rec.709"
        }
    }
}

// MARK: - 3D LUT Preset

struct LUTPreset: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let subtitle: String
    var detailHint: String = ""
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
        detailHint: "Màu trung thực từ cảm biến iPhone 15 Pro, không áp bộ lọc LUT.",
        category: "Gốc",
        genre: .all,
        fileName: nil,
        isBuiltIn: true,
        accentHex: "#FFFFFF"
    )
}

// MARK: - 8 Famous Cinema Log Profiles + Off

enum CinemaLogProfile: String, CaseIterable, Identifiable, Codable {
    case off = "OFF"
    case appleLog = "Apple Log"
    case sonySLog3 = "Sony S-Log3"
    case sonySLog2 = "Sony S-Log2"
    case arriLogC4 = "ARRI LogC4"
    case canonCLog3 = "Canon C-Log3"
    case fujiFLog2 = "Fuji F-Log2"
    case djiDLogM = "DJI D-Log M"
    case redLog3G10 = "RED Log3G10"

    var id: String { rawValue }

    var shortBadge: String {
        switch self {
        case .off: return "STD"
        case .appleLog: return "A-LOG"
        case .sonySLog3: return "S-LOG3"
        case .sonySLog2: return "S-LOG2"
        case .arriLogC4: return "LOGC4"
        case .canonCLog3: return "C-LOG3"
        case .fujiFLog2: return "F-LOG2"
        case .djiDLogM: return "D-LOGM"
        case .redLog3G10: return "LOG3G10"
        }
    }

    var subtitle: String {
        switch self {
        case .off: return "Quay/chụp ăn ngay áp màu LUT trực tiếp"
        case .appleLog: return "Chuẩn Apple Log iPhone Pro — tối ưu cảm biến Apple"
        case .sonySLog3: return "Sony FX3 / A7S III (S-Gamut3.Cine) — dải động cực rộng"
        case .sonySLog2: return "Sony Alpha S-Log2 — giữ chi tiết trời & vùng sáng mạnh"
        case .arriLogC4: return "Hollywood ARRI Alexa 35 — vùng sáng chuyển mượt như phim nhựa"
        case .canonCLog3: return "Canon Cinema EOS — giữ màu da hồng ấm dễ kéo màu"
        case .fujiFLog2: return "Fujifilm X-H2S / GFX — dải sáng rộng, chuyển màu tự nhiên"
        case .djiDLogM: return "Phẳng vừa phải kiểu DJI — kéo màu siêu nhanh trên CapCut"
        case .redLog3G10: return "RED V-Raptor Cinema — tương phản điện ảnh hậu kỳ chuyên sâu"
        }
    }

    var encoderCubeFile: String? {
        switch self {
        case .off: return nil
        case .appleLog: return "Encode_AppleLog.cube"
        case .sonySLog3: return "Encode_SonySLog3.cube"
        case .sonySLog2: return "Encode_SonySLog2.cube"
        case .arriLogC4: return "Encode_ARRILogC4.cube"
        case .canonCLog3: return "Encode_CanonCLog3.cube"
        case .fujiFLog2: return "Encode_FujiFLog2.cube"
        case .djiDLogM: return "Encode_DJIDLogM.cube"
        case .redLog3G10: return "Encode_REDLog3G10.cube"
        }
    }

    var delogCubeFile: String? {
        switch self {
        case .off: return nil
        case .appleLog: return "DeLog_AppleLog.cube"
        case .sonySLog3: return "DeLog_SonySLog3.cube"
        case .sonySLog2: return "DeLog_SonySLog2.cube"
        case .arriLogC4: return "DeLog_ARRILogC4.cube"
        case .canonCLog3: return "DeLog_CanonCLog3.cube"
        case .fujiFLog2: return "DeLog_FujiFLog2.cube"
        case .djiDLogM: return "DeLog_DJIDLogM.cube"
        case .redLog3G10: return "DeLog_REDLog3G10.cube"
        }
    }
}

// MARK: - Tone & Color Pad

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
            name: "Da Trắng Hồng Peach Milk",
            lutID: "peach_milk_portrait",
            lutIntensity: 0.88,
            toneStyle: ToneStyle(tone: 0.12, color: 0.04, warmth: 0.04),
            filmLook: FilmLook(grain: 0.05, bloom: 0.16, vignette: 0.06),
            evBias: 0.3
        ),
        CameraRecipe(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            name: "Trời Biển Nhật Okinawa",
            lutID: "okinawa_clear_sea",
            lutIntensity: 0.92,
            toneStyle: ToneStyle(tone: 0.08, color: 0.12, warmth: -0.06),
            filmLook: FilmLook(grain: 0.05, bloom: 0.10, vignette: 0.05),
            evBias: 0.2
        ),
        CameraRecipe(
            id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            name: "Fuji X100VI Đường Phố",
            lutID: "fuji_reala_ace",
            lutIntensity: 0.92,
            toneStyle: ToneStyle(tone: -0.08, color: 0.05, warmth: 0.05),
            filmLook: FilmLook(grain: 0.16, bloom: 0.10, vignette: 0.14),
            evBias: -0.2
        ),
        CameraRecipe(
            id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            name: "Sài Gòn Cafe Sáng",
            lutID: "saigon_coffee_morning",
            lutIntensity: 0.88,
            toneStyle: ToneStyle(tone: 0.05, color: 0.08, warmth: 0.15),
            filmLook: FilmLook(grain: 0.14, bloom: 0.22, vignette: 0.12),
            evBias: 0.1
        ),
        CameraRecipe(
            id: UUID(uuidString: "55555555-5555-5555-5555-555555555555")!,
            name: "Đà Lạt Sương Rừng Thông",
            lutID: "dalat_misty",
            lutIntensity: 0.90,
            toneStyle: ToneStyle(tone: -0.06, color: 0.05, warmth: -0.08),
            filmLook: FilmLook(grain: 0.14, bloom: 0.20, vignette: 0.18),
            evBias: -0.2
        ),
        CameraRecipe(
            id: UUID(uuidString: "66666666-6666-6666-6666-666666666666")!,
            name: "Đêm Hồng Kông Wong Kar-wai",
            lutID: "wong_kar_wai_90s",
            lutIntensity: 0.90,
            toneStyle: ToneStyle(tone: -0.14, color: 0.12, warmth: 0.04),
            filmLook: FilmLook(grain: 0.22, bloom: 0.36, vignette: 0.25),
            evBias: -0.4
        ),
        CameraRecipe(
            id: UUID(uuidString: "77777777-7777-7777-7777-777777777777")!,
            name: "Leica M11 Monochrom",
            lutID: "leica_monochrom_silver",
            lutIntensity: 1.0,
            toneStyle: ToneStyle(tone: -0.15, color: 0.0, warmth: 0.0),
            filmLook: FilmLook(grain: 0.22, bloom: 0.08, vignette: 0.24),
            evBias: -0.3
        )
    ]
}

// MARK: - Focal Length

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

// MARK: - Video 4K & FPS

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
    case portrait = "CHÂN DUNG"
    case video = "VIDEO"

    var id: String { rawValue }
}

// MARK: - Portrait Optical Bokeh Lens Styles & Simulated Aperture

enum PortraitLensStyle: String, CaseIterable, Identifiable, Codable {
    case noctilux = "Noctilux 50"
    case summilux = "Summilux 35"
    case canon85L = "Canon 85L"
    case helios58 = "Helios Swirl"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .noctilux: return "Bokeh tròn kem mịn Leica f/1.2"
        case .summilux: return "Xóa phông tự nhiên điện ảnh"
        case .canon85L: return "Chân dung kem bơ, tách khối 3D"
        case .helios58: return "Viền bóng bokeh sáng rõ cổ điển"
        }
    }

    var ringAmount: Float {
        switch self {
        case .noctilux: return 0.62
        case .summilux: return 0.30
        case .canon85L: return 0.22
        case .helios58: return 0.88
        }
    }

    var ringSize: Float {
        switch self {
        case .noctilux: return 0.11
        case .summilux: return 0.08
        case .canon85L: return 0.09
        case .helios58: return 0.15
        }
    }

    var softness: Float {
        switch self {
        case .noctilux: return 0.95
        case .summilux: return 1.15
        case .canon85L: return 1.35
        case .helios58: return 0.68
        }
    }

    var blurMultiplier: Double {
        switch self {
        case .noctilux: return 1.12
        case .summilux: return 0.95
        case .canon85L: return 1.18
        case .helios58: return 1.05
        }
    }
}

enum FrameStyle: String, CaseIterable, Identifiable {
    case none = "No Frame"
    case leicaWhite = "Leica W"
    case leicaDark = "Leica B"
    case polaroid = "Polaroid"
    case film35mm = "35mm Film"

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
