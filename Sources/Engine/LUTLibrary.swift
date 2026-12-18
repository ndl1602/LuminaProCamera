import Foundation
import SwiftUI

/// Manages 148+ built-in categorized 3D LUTs across 12 Vietnamese photography & cinema genres,
/// 8 mathematical Cinema Log Encoder/De-Log cubes, custom `.cube` imports, and Recipes.
final class LUTLibrary: ObservableObject {
    @Published var presets: [LUTPreset] = [] {
        didSet { rebuildGenreCache() }
    }
    @Published var recipes: [CameraRecipe] = []
    @Published var favoriteIDs: Set<String> = []

    private var cachedPresetsByGenre: [LUTCategory: [LUTPreset]] = [:]
    private var cachedCountsByGenre: [LUTCategory: Int] = [:]

    private let recipesKey = "NDLProCam.SavedRecipes.v2_1"
    private let customLUTsKey = "NDLProCam.CustomLUTs.v2_1"
    private let favoritesKey = "NDLProCam.Favorites.v2_1"

    init() {
        loadAll()
    }

    private func rebuildGenreCache() {
        var byGenre: [LUTCategory: [LUTPreset]] = [:]
        var counts: [LUTCategory: Int] = [:]
        byGenre[.all] = presets
        counts[.all] = max(0, presets.count - 1)
        for genre in LUTCategory.allCases where genre != .all {
            let list = presets.filter { $0.id == "none" || $0.genre == genre }
            byGenre[genre] = list
            counts[genre] = max(0, list.count - 1)
        }
        cachedPresetsByGenre = byGenre
        cachedCountsByGenre = counts
    }

    func presets(for genre: LUTCategory, searchText: String = "") -> [LUTPreset] {
        let base = cachedPresetsByGenre[genre] ?? presets
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.name.lowercased().contains(q)
                || $0.subtitle.lowercased().contains(q)
                || $0.detailHint.lowercased().contains(q)
                || $0.category.lowercased().contains(q)
        }
    }

    func count(for genre: LUTCategory) -> Int {
        cachedCountsByGenre[genre] ?? 0
    }

    func toggleFavorite(_ preset: LUTPreset) {
        if favoriteIDs.contains(preset.id) {
            favoriteIDs.remove(preset.id)
        } else {
            favoriteIDs.insert(preset.id)
        }
        UserDefaults.standard.set(Array(favoriteIDs), forKey: favoritesKey)
    }

    func loadAll() {
        var combined = BuiltInLUTCatalog.all
        if let data = UserDefaults.standard.data(forKey: customLUTsKey),
           let custom = try? JSONDecoder().decode([LUTPreset].self, from: data) {
            for item in custom where !combined.contains(where: { $0.id == item.id }) {
                combined.append(item)
            }
        }
        self.presets = combined

        if let favArr = UserDefaults.standard.stringArray(forKey: favoritesKey) {
            self.favoriteIDs = Set(favArr)
        }

        if let data = UserDefaults.standard.data(forKey: recipesKey),
           let saved = try? JSONDecoder().decode([CameraRecipe].self, from: data),
           !saved.isEmpty {
            self.recipes = saved
        } else {
            self.recipes = CameraRecipe.defaults
        }
    }

    func parsedBundleCube(named fileName: String?) -> ParsedLUT? {
        guard let fileName else { return nil }
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        if let url = Bundle.main.url(forResource: base, withExtension: ext, subdirectory: "LUTs")
            ?? Bundle.main.url(forResource: base, withExtension: ext) {
            return CubeLUTParser.shared.loadLUT(from: url)
        }
        return nil
    }

    func parsedLUT(for preset: LUTPreset) -> ParsedLUT? {
        guard let fileName = preset.fileName else { return nil }
        if preset.isBuiltIn {
            return parsedBundleCube(named: fileName)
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
            name: String(originalName.prefix(18)),
            subtitle: "LUT tự nhập (.cube)",
            detailHint: "File 3D LUT .cube do bạn tự nhập từ máy.",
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
            detailHint: item.subtitle,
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
