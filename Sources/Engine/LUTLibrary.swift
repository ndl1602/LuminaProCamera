import Foundation
import SwiftUI

/// Manages 29 built-in categorized 3D LUTs across every photography genre,
/// plus custom `.cube` imports, online LUT downloads, and saved Recipes.
final class LUTLibrary: ObservableObject {
    @Published var presets: [LUTPreset] = []
    @Published var recipes: [CameraRecipe] = []

    private let recipesKey = "NDLProCam.SavedRecipes.v2"
    private let customLUTsKey = "NDLProCam.CustomLUTs.v2"

    static let builtInPresets: [LUTPreset] = [
        .none,

        // MARK: - Chân dung (Portrait — Da đẹp, mịn, sáng mặt)
        LUTPreset(
            id: "seoul_soft_portrait",
            name: "Seoul Portrait",
            subtitle: "Da trắng mịn Hàn",
            category: "Chân dung",
            genre: .portrait,
            fileName: "SeoulSoftPortrait.cube",
            isBuiltIn: true,
            accentHex: "#F5B7B1"
        ),
        LUTPreset(
            id: "kodak_portra_400",
            name: "Portra 400",
            subtitle: "Màu da ấm film",
            category: "Chân dung",
            genre: .portrait,
            fileName: "KodakPortra400.cube",
            isBuiltIn: true,
            accentHex: "#E3A869"
        ),
        LUTPreset(
            id: "fuji_astia_soft",
            name: "Fuji Astia",
            subtitle: "Tôn da dịu nhẹ",
            category: "Chân dung",
            genre: .portrait,
            fileName: "FujiAstia.cube",
            isBuiltIn: true,
            accentHex: "#F7A072"
        ),
        LUTPreset(
            id: "pastel_summer",
            name: "Pastel Summer",
            subtitle: "Nắng hè trong trẻo",
            category: "Chân dung",
            genre: .portrait,
            fileName: "PastelSummer.cube",
            isBuiltIn: true,
            accentHex: "#FFB5A7"
        ),
        LUTPreset(
            id: "golden_hour_pro",
            name: "Golden Hour",
            subtitle: "Ngược nắng chiều",
            category: "Chân dung",
            genre: .portrait,
            fileName: "GoldenHourPro.cube",
            isBuiltIn: true,
            accentHex: "#F2B84B"
        ),
        LUTPreset(
            id: "fuji_pro_400h",
            name: "Fuji Pro 400H",
            subtitle: "Ảnh cưới pastel",
            category: "Chân dung",
            genre: .portrait,
            fileName: "FujiPro400H.cube",
            isBuiltIn: true,
            accentHex: "#9AD1D4"
        ),

        // MARK: - Trời & Cảnh (Sky, Clouds, Sea, Travel & Nature)
        LUTPreset(
            id: "tokyo_airy_blue",
            name: "Tokyo Airy",
            subtitle: "Trời xanh Nhật",
            category: "Trời & Cảnh",
            genre: .sky,
            fileName: "TokyoAiryBlue.cube",
            isBuiltIn: true,
            accentHex: "#6EC6FF"
        ),
        LUTPreset(
            id: "fuji_velvia_50",
            name: "Fuji Velvia 50",
            subtitle: "Trời & biển rực rỡ",
            category: "Trời & Cảnh",
            genre: .sky,
            fileName: "FujiVelvia50.cube",
            isBuiltIn: true,
            accentHex: "#2EC4B6"
        ),
        LUTPreset(
            id: "sony_vivid_travel",
            name: "Sony Vivid",
            subtitle: "Du lịch trong nét",
            category: "Trời & Cảnh",
            genre: .sky,
            fileName: "SonyVividTravel.cube",
            isBuiltIn: true,
            accentHex: "#48CAE4"
        ),
        LUTPreset(
            id: "dalat_misty_pine",
            name: "Đà Lạt Misty",
            subtitle: "Rừng thông sương",
            category: "Trời & Cảnh",
            genre: .sky,
            fileName: "DalatMistyPine.cube",
            isBuiltIn: true,
            accentHex: "#4E8D7C"
        ),
        LUTPreset(
            id: "kyoto_matcha",
            name: "Kyoto Matcha",
            subtitle: "Cây cỏ xanh trà",
            category: "Trời & Cảnh",
            genre: .sky,
            fileName: "KyotoMatcha.cube",
            isBuiltIn: true,
            accentHex: "#7FB069"
        ),

        // MARK: - Đường phố (Street & Urban)
        LUTPreset(
            id: "fuji_classic_chrome",
            name: "Classic Chrome",
            subtitle: "Fuji đường phố",
            category: "Đường phố",
            genre: .street,
            fileName: "FujiClassicChrome.cube",
            isBuiltIn: true,
            accentHex: "#5EA3A3"
        ),
        LUTPreset(
            id: "ricoh_gr_positive",
            name: "GR Positive",
            subtitle: "Ricoh sắc nét",
            category: "Đường phố",
            genre: .street,
            fileName: "RicohGRPositive.cube",
            isBuiltIn: true,
            accentHex: "#D96B52"
        ),
        LUTPreset(
            id: "fuji_classic_neg",
            name: "Classic Neg",
            subtitle: "Phố cổ hoài niệm",
            category: "Đường phố",
            genre: .street,
            fileName: "FujiClassicNeg.cube",
            isBuiltIn: true,
            accentHex: "#D47E5B"
        ),
        LUTPreset(
            id: "sony_street_grit",
            name: "Sony Street",
            subtitle: "Bụi bặm cá tính",
            category: "Đường phố",
            genre: .street,
            fileName: "SonyStreetGrit.cube",
            isBuiltIn: true,
            accentHex: "#9E829C"
        ),

        // MARK: - Cafe & Food (Lifestyle, Coffee, Warm Indoor)
        LUTPreset(
            id: "cafe_warm_cozy",
            name: "Cafe Warm",
            subtitle: "Đèn vàng ấm áp",
            category: "Cafe & Food",
            genre: .cafe,
            fileName: "CafeWarmCozy.cube",
            isBuiltIn: true,
            accentHex: "#C68B59"
        ),
        LUTPreset(
            id: "kodak_gold_200",
            name: "Kodak Gold",
            subtitle: "Nắng vàng đồ ăn",
            category: "Cafe & Food",
            genre: .cafe,
            fileName: "KodakGold200.cube",
            isBuiltIn: true,
            accentHex: "#F4C430"
        ),
        LUTPreset(
            id: "vintage_70s",
            name: "Vintage 1970s",
            subtitle: "Retro hoài cổ",
            category: "Cafe & Food",
            genre: .cafe,
            fileName: "Vintage1970s.cube",
            isBuiltIn: true,
            accentHex: "#D4A373"
        ),
        LUTPreset(
            id: "sony_clean_vlog",
            name: "Sony Clean",
            subtitle: "Sáng sạch Vlog",
            category: "Cafe & Food",
            genre: .cafe,
            fileName: "SonyCleanVlog.cube",
            isBuiltIn: true,
            accentHex: "#4FC3F7"
        ),

        // MARK: - Chụp đêm (Night & Neon)
        LUTPreset(
            id: "tokyo_night_800",
            name: "CineStill 800T",
            subtitle: "Đèn đường Neon",
            category: "Chụp đêm",
            genre: .night,
            fileName: "TokyoNight800T.cube",
            isBuiltIn: true,
            accentHex: "#7A6CF0"
        ),
        LUTPreset(
            id: "cyberpunk_night",
            name: "Cyberpunk",
            subtitle: "Đêm tím xanh",
            category: "Chụp đêm",
            genre: .night,
            fileName: "CyberpunkNeon.cube",
            isBuiltIn: true,
            accentHex: "#C77DFF"
        ),
        LUTPreset(
            id: "moody_forest",
            name: "Moody Dark",
            subtitle: "Tối sâu trầm ấm",
            category: "Chụp đêm",
            genre: .night,
            fileName: "MoodyDarkForest.cube",
            isBuiltIn: true,
            accentHex: "#3D5A4C"
        ),

        // MARK: - Điện ảnh (Cinema, 4K Video & Log Conversion)
        LUTPreset(
            id: "cine_teal_orange",
            name: "Cine 2383",
            subtitle: "Teal & Orange",
            category: "Điện ảnh",
            genre: .cinema,
            fileName: "CineTealOrange.cube",
            isBuiltIn: true,
            accentHex: "#3AA8C1"
        ),
        LUTPreset(
            id: "fuji_eterna_cinema",
            name: "Fuji Eterna",
            subtitle: "Điện ảnh mềm dịu",
            category: "Điện ảnh",
            genre: .cinema,
            fileName: "FujiEternaCinema.cube",
            isBuiltIn: true,
            accentHex: "#5D8AA8"
        ),
        LUTPreset(
            id: "sony_scinetone",
            name: "S-Cinetone",
            subtitle: "Sony FX Cinema",
            category: "Điện ảnh",
            genre: .cinema,
            fileName: "SonySCinetone.cube",
            isBuiltIn: true,
            accentHex: "#E09F3E"
        ),
        LUTPreset(
            id: "log_to_rec709",
            name: "Log → Rec.709",
            subtitle: "Chuẩn hóa file Log",
            category: "Điện ảnh",
            genre: .cinema,
            fileName: "LogToRec709.cube",
            isBuiltIn: true,
            accentHex: "#38B000"
        ),

        // MARK: - Đen trắng (B&W Art)
        LUTPreset(
            id: "leica_monochrome",
            name: "Leica Mono",
            subtitle: "Đen trắng Leica",
            category: "Đen trắng",
            genre: .bw,
            fileName: "LeicaMonochrome.cube",
            isBuiltIn: true,
            accentHex: "#D0D0D0"
        ),
        LUTPreset(
            id: "kodak_trix_400",
            name: "Kodak Tri-X",
            subtitle: "Film hạt cổ điển",
            category: "Đen trắng",
            genre: .bw,
            fileName: "KodakTriX400.cube",
            isBuiltIn: true,
            accentHex: "#9E9E9E"
        ),
        LUTPreset(
            id: "noir_dramatic",
            name: "Noir Cinema",
            subtitle: "Tương phản kịch tính",
            category: "Đen trắng",
            genre: .bw,
            fileName: "NoirDramatic.cube",
            isBuiltIn: true,
            accentHex: "#6E6E6E"
        )
    ]

    init() {
        loadAll()
    }

    func presets(for genre: LUTCategory) -> [LUTPreset] {
        if genre == .all { return presets }
        let filtered = presets.filter { $0.id == "none" || $0.genre == genre }
        return filtered
    }

    func loadAll() {
        var combined = Self.builtInPresets
        if let data = UserDefaults.standard.data(forKey: customLUTsKey),
           let custom = try? JSONDecoder().decode([LUTPreset].self, from: data) {
            for item in custom where !combined.contains(where: { $0.id == item.id }) {
                combined.append(item)
            }
        }
        self.presets = combined

        if let data = UserDefaults.standard.data(forKey: recipesKey),
           let saved = try? JSONDecoder().decode([CameraRecipe].self, from: data),
           !saved.isEmpty {
            self.recipes = saved
        } else {
            self.recipes = CameraRecipe.defaults
        }
    }

    func parsedLUT(for preset: LUTPreset) -> ParsedLUT? {
        guard let fileName = preset.fileName else { return nil }
        if preset.isBuiltIn {
            let base = (fileName as NSString).deletingPathExtension
            let ext = (fileName as NSString).pathExtension
            if let url = Bundle.main.url(forResource: base, withExtension: ext, subdirectory: "LUTs")
                ?? Bundle.main.url(forResource: base, withExtension: ext) {
                return CubeLUTParser.shared.loadLUT(from: url)
            }
            return nil
        } else {
            let url = customLUTsDirectory().appendingPathComponent(fileName)
            return CubeLUTParser.shared.loadLUT(from: url)
        }
    }

    func importCubeFile(from sourceURL: URL) -> LUTPreset? {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { sourceURL.stopAccessingSecurityScopedResource() }
        }

        guard CubeLUTParser.shared.loadLUT(from: sourceURL) != nil else {
            return nil
        }

        let dir = customLUTsDirectory()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let originalName = sourceURL.deletingPathExtension().lastPathComponent
        let cleanFileName = "\(UUID().uuidString.prefix(8))_\(sourceURL.lastPathComponent)"
        let destURL = dir.appendingPathComponent(cleanFileName)

        do {
            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
        } catch {
            return nil
        }

        let newPreset = LUTPreset(
            id: "custom_\(UUID().uuidString.prefix(8))",
            name: String(originalName.prefix(16)),
            subtitle: "Custom .cube",
            category: "Tự nhập",
            genre: .all,
            fileName: cleanFileName,
            isBuiltIn: false,
            accentHex: "#FF9F0A"
        )

        var custom = presets.filter { !$0.isBuiltIn }
        custom.append(newPreset)
        if let encoded = try? JSONEncoder().encode(custom) {
            UserDefaults.standard.set(encoded, forKey: customLUTsKey)
        }
        presets.append(newPreset)
        return newPreset
    }

    func installDownloadedLUT(item: OnlineLUTItem, cubeText: String) -> LUTPreset? {
        guard CubeLUTParser.shared.parse(cubeText: cubeText) != nil else {
            return nil
        }

        let dir = customLUTsDirectory()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let destURL = dir.appendingPathComponent(item.fileName)
        do {
            try cubeText.write(to: destURL, atomically: true, encoding: .utf8)
        } catch {
            return nil
        }

        let preset = LUTPreset(
            id: item.id,
            name: item.name,
            subtitle: item.subtitle,
            category: item.category,
            genre: .all,
            fileName: item.fileName,
            isBuiltIn: false,
            accentHex: item.accentHex
        )

        var custom = presets.filter { !$0.isBuiltIn && $0.id != item.id }
        custom.append(preset)
        if let encoded = try? JSONEncoder().encode(custom) {
            UserDefaults.standard.set(encoded, forKey: customLUTsKey)
        }
        presets.removeAll { $0.id == item.id }
        presets.append(preset)
        return preset
    }

    func saveRecipe(_ recipe: CameraRecipe) {
        recipes.insert(recipe, at: 0)
        persistRecipes()
    }

    func deleteRecipe(_ recipe: CameraRecipe) {
        recipes.removeAll { $0.id == recipe.id }
        persistRecipes()
    }

    private func persistRecipes() {
        if let data = try? JSONEncoder().encode(recipes) {
            UserDefaults.standard.set(data, forKey: recipesKey)
        }
    }

    private func customLUTsDirectory() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("CustomLUTs", isDirectory: true)
    }
}
