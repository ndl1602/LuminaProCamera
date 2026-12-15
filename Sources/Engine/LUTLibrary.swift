import Foundation
import SwiftUI

/// Manages built-in curated film/cinema LUTs, user-imported `.cube` LUTs, and saved Camera Recipes.
final class LUTLibrary: ObservableObject {
    @Published var presets: [LUTPreset] = []
    @Published var recipes: [CameraRecipe] = []

    private let recipesKey = "LuminaPro.SavedRecipes.v1"
    private let customLUTsKey = "LuminaPro.CustomLUTs.v1"

    static let builtInPresets: [LUTPreset] = [
        .none,
        LUTPreset(
            id: "fuji_classic_chrome",
            name: "Classic Chrome",
            subtitle: "Fuji Street",
            category: "Film",
            fileName: "FujiClassicChrome.cube",
            isBuiltIn: true,
            accentHex: "#5EA3A3"
        ),
        LUTPreset(
            id: "kodak_portra_400",
            name: "Portra 400",
            subtitle: "Skin & Warmth",
            category: "Film",
            fileName: "KodakPortra400.cube",
            isBuiltIn: true,
            accentHex: "#E3A869"
        ),
        LUTPreset(
            id: "ricoh_gr_positive",
            name: "GR Positive",
            subtitle: "Crisp Punchy",
            category: "Street",
            fileName: "RicohGRPositive.cube",
            isBuiltIn: true,
            accentHex: "#D96B52"
        ),
        LUTPreset(
            id: "leica_monochrome",
            name: "Leica Mono",
            subtitle: "High Contrast B&W",
            category: "B&W",
            fileName: "LeicaMonochrome.cube",
            isBuiltIn: true,
            accentHex: "#A8A8A8"
        ),
        LUTPreset(
            id: "cine_teal_orange",
            name: "Cine 2383",
            subtitle: "Teal & Orange",
            category: "Cinema",
            fileName: "CineTealOrange.cube",
            isBuiltIn: true,
            accentHex: "#3AA8C1"
        ),
        LUTPreset(
            id: "golden_hour_pro",
            name: "Golden Hour",
            subtitle: "Warm Sunset",
            category: "Portrait",
            fileName: "GoldenHourPro.cube",
            isBuiltIn: true,
            accentHex: "#F2B84B"
        ),
        LUTPreset(
            id: "tokyo_night_800",
            name: "CineStill 800T",
            subtitle: "Neon Night",
            category: "Night",
            fileName: "TokyoNight800T.cube",
            isBuiltIn: true,
            accentHex: "#7A6CF0"
        ),
        // Imported from ZV-E10 LUT Studio
        LUTPreset(
            id: "tokyo_airy_blue",
            name: "Tokyo Airy",
            subtitle: "Trong trẻo Nhật",
            category: "Asian",
            fileName: "TokyoAiryBlue.cube",
            isBuiltIn: true,
            accentHex: "#6EC6FF"
        ),
        LUTPreset(
            id: "seoul_soft_portrait",
            name: "Seoul Portrait",
            subtitle: "Mịn da Hàn Quốc",
            category: "Portrait",
            fileName: "SeoulSoftPortrait.cube",
            isBuiltIn: true,
            accentHex: "#F5B7B1"
        ),
        LUTPreset(
            id: "dalat_misty_pine",
            name: "Đà Lạt Misty",
            subtitle: "Rừng thông sương",
            category: "Asian",
            fileName: "DalatMistyPine.cube",
            isBuiltIn: true,
            accentHex: "#4E8D7C"
        ),
        LUTPreset(
            id: "cafe_warm_cozy",
            name: "Cafe Warm",
            subtitle: "Ấm áp cổ điển",
            category: "Lifestyle",
            fileName: "CafeWarmCozy.cube",
            isBuiltIn: true,
            accentHex: "#C68B59"
        ),
        LUTPreset(
            id: "fuji_classic_neg",
            name: "Classic Neg",
            subtitle: "Fuji Film",
            category: "Film",
            fileName: "FujiClassicNeg.cube",
            isBuiltIn: true,
            accentHex: "#D47E5B"
        ),
        LUTPreset(
            id: "fuji_eterna_cinema",
            name: "Fuji Eterna",
            subtitle: "Điện ảnh dịu",
            category: "Cinema",
            fileName: "FujiEternaCinema.cube",
            isBuiltIn: true,
            accentHex: "#5D8AA8"
        ),
        LUTPreset(
            id: "kodak_gold_200",
            name: "Kodak Gold",
            subtitle: "Nắng vàng 200",
            category: "Film",
            fileName: "KodakGold200.cube",
            isBuiltIn: true,
            accentHex: "#F4C430"
        ),
        LUTPreset(
            id: "sony_clean_vlog",
            name: "Sony Clean",
            subtitle: "ZV-E10 Vlog",
            category: "Sony",
            fileName: "SonyCleanVlog.cube",
            isBuiltIn: true,
            accentHex: "#4FC3F7"
        )
    ]

    init() {
        loadAll()
    }

    func loadAll() {
        var combined = Self.builtInPresets
        if let data = UserDefaults.standard.data(forKey: customLUTsKey),
           let custom = try? JSONDecoder().decode([LUTPreset].self, from: data) {
            combined.append(contentsOf: custom)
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

        // Validate it parses as a valid 3D .cube LUT first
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
            category: "Custom",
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
