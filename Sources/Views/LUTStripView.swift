import SwiftUI
import UniformTypeIdentifiers

/// Categorized 148+ Film-Strip LUT Selector with 12 Vietnamese photography genre tabs,
/// count badges, full searchable LUT Browser, `.cube` importer, and Online LUT Store.
struct LUTStripView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject var library: LUTLibrary
    @State private var isImportingCube = false
    @State private var showOnlineStore = false
    @State private var showFullBrowser = false

    private var filteredPresets: [LUTPreset] {
        library.presets(for: camera.selectedGenre)
    }

    var body: some View {
        VStack(spacing: 6) {
            // 1. Intensity slider (when a LUT is active) + Smart Genre Guide Hint
            HStack(spacing: 8) {
                if camera.selectedLUT.fileName != nil {
                    Text(camera.selectedLUT.name.uppercased())
                        .font(.system(size: 9.5, weight: .heavy))
                        .lineLimit(1)
                        .foregroundStyle(camera.selectedLUT.accentColor)
                    Slider(
                        value: Binding(
                            get: { camera.lutIntensity },
                            set: {
                                camera.lutIntensity = $0
                                camera.syncRenderState()
                            }
                        ),
                        in: 0.0...1.0
                    )
                    .tint(camera.selectedLUT.accentColor)
                    Text("\(Int(camera.lutIntensity * 100))%")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 32, alignment: .trailing)
                } else {
                    Image(systemName: camera.selectedGenre.icon)
                        .font(.system(size: 10))
                        .foregroundStyle(.yellow)
                    Text(camera.selectedGenre.guideHint)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 14)

            // 2. 12 Categorized Genre Tabs with LUT Counts
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    // Quick Search All 148+ LUTs button
                    Button {
                        showFullBrowser = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("Tìm màu")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(.yellow)
                        .padding(.horizontal, 9)
                        .frame(height: 24)
                        .background(Color.yellow.opacity(0.15))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.yellow.opacity(0.45), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)

                    ForEach(LUTCategory.allCases) { genre in
                        let active = camera.selectedGenre == genre
                        let count = library.count(for: genre)
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                camera.selectedGenre = genre
                            }
                            UISelectionFeedbackGenerator().selectionChanged()
                            camera.showToast("\(genre.rawValue): \(genre.guideHint)")
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: genre.icon)
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text("\(genre.rawValue) (\(count))")
                                    .font(.system(size: 10, weight: active ? .bold : .medium))
                            }
                            .foregroundStyle(active ? .black : .white.opacity(0.78))
                            .padding(.horizontal, 9)
                            .frame(height: 24)
                            .background(active ? Color.yellow : Color.white.opacity(0.09))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
            }

            // 3. Filtered LUT Film Strip
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    if camera.selectedGenre == .all {
                        Button {
                            showOnlineStore = true
                        } label: {
                            VStack(spacing: 2) {
                                Image(systemName: "icloud.and.arrow.down.fill")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.cyan)
                                Text("Kho LUT")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.9))
                            }
                            .frame(width: 52, height: 44)
                            .background(Color.cyan.opacity(0.14))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.cyan.opacity(0.45), lineWidth: 0.9)
                            )
                        }
                        .buttonStyle(.plain)

                        Button {
                            isImportingCube = true
                        } label: {
                            VStack(spacing: 2) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.yellow)
                                Text(".cube")
                                    .font(.system(size: 8.5, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                            .frame(width: 48, height: 44)
                            .background(Color.white.opacity(0.09))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.yellow.opacity(0.4), style: StrokeStyle(lineWidth: 0.9, dash: [3, 3]))
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(filteredPresets) { preset in
                        let isSelected = camera.selectedLUT.id == preset.id
                        Button {
                            camera.selectedLUT = preset
                            UISelectionFeedbackGenerator().selectionChanged()
                            if preset.id != "none" {
                                camera.showToast("\(preset.name) — \(preset.subtitle)")
                            }
                        } label: {
                            VStack(spacing: 1.5) {
                                HStack(spacing: 3.5) {
                                    Circle()
                                        .fill(preset.accentColor)
                                        .frame(width: 5.5, height: 5.5)
                                    Text(preset.category.uppercased())
                                        .font(.system(size: 7.5, weight: .bold))
                                        .foregroundStyle(isSelected ? .black.opacity(0.72) : .white.opacity(0.52))
                                }
                                Text(preset.name)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .lineLimit(1)
                                    .foregroundStyle(isSelected ? .black : .white)
                                Text(preset.subtitle)
                                    .font(.system(size: 8))
                                    .lineLimit(1)
                                    .foregroundStyle(isSelected ? .black.opacity(0.68) : .white.opacity(0.55))
                            }
                            .padding(.horizontal, 9)
                            .frame(height: 44)
                            .background(isSelected ? Color.white : Color.white.opacity(0.09))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(isSelected ? preset.accentColor : Color.white.opacity(0.12), lineWidth: isSelected ? 1.8 : 0.75)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
            }
        }
        .fileImporter(
            isPresented: $isImportingCube,
            allowedContentTypes: [UTType.plainText, UTType.data],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    if let imported = library.importCubeFile(from: url) {
                        camera.selectedLUT = imported
                        camera.showToast("Đã nhập LUT: \(imported.name)")
                    } else {
                        camera.showToast("File .cube không hợp lệ")
                    }
                }
            case .failure:
                break
            }
        }
        .sheet(isPresented: $showOnlineStore) {
            OnlineLUTStoreView(camera: camera, library: library)
        }
        .sheet(isPresented: $showFullBrowser) {
            FullLUTBrowserSheetView(camera: camera, library: library)
        }
    }
}

// MARK: - Full Searchable 148+ LUT Browser with Vietnamese Shooting Guides

struct FullLUTBrowserSheetView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject var library: LUTLibrary
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var filterGenre: LUTCategory = .all
    @State private var favoritesOnly = false

    private var matchingPresets: [LUTPreset] {
        let base = library.presets(for: filterGenre, searchText: searchText)
        if favoritesOnly {
            return base.filter { library.favoriteIDs.contains($0.id) }
        }
        return base
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Horizontal Category Filter Bar
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Button {
                            favoritesOnly.toggle()
                        } label: {
                            Label("Yêu thích", systemImage: favoritesOnly ? "star.fill" : "star")
                                .font(.caption.bold())
                                .foregroundStyle(favoritesOnly ? .black : .yellow)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(favoritesOnly ? Color.yellow : Color.white.opacity(0.1))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        ForEach(LUTCategory.allCases) { genre in
                            let active = filterGenre == genre && !favoritesOnly
                            Button {
                                favoritesOnly = false
                                filterGenre = genre
                            } label: {
                                Text("\(genre.rawValue) (\(library.count(for: genre)))")
                                    .font(.caption.bold())
                                    .foregroundStyle(active ? .black : .white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(active ? Color.yellow : Color.white.opacity(0.1))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }

                List {
                    Section(filterGenre.guideHint) {
                        ForEach(matchingPresets) { preset in
                            let selected = camera.selectedLUT.id == preset.id
                            let isFav = library.favoriteIDs.contains(preset.id)
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(preset.accentColor)
                                    .frame(width: 12, height: 12)

                                Button {
                                    camera.selectedLUT = preset
                                    camera.selectedGenre = (filterGenre == .all) ? camera.selectedGenre : filterGenre
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(preset.name)
                                                .font(.subheadline.bold())
                                                .foregroundStyle(selected ? .yellow : .white)
                                            Text(preset.category)
                                                .font(.system(size: 9, weight: .bold))
                                                .foregroundStyle(.secondary)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color.white.opacity(0.08))
                                                .clipShape(Capsule())
                                        }
                                        Text(preset.detailHint.isEmpty ? preset.subtitle : preset.detailHint)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                }
                                .buttonStyle(.plain)

                                Spacer()

                                if preset.id != "none" {
                                    Button {
                                        library.toggleFavorite(preset)
                                    } label: {
                                        Image(systemName: isFav ? "star.fill" : "star")
                                            .foregroundStyle(isFav ? .yellow : .gray)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Tìm màu (vd: da trắng, Đà Lạt, trời, Leica, cưới...)")
            .navigationTitle("Thư Viện 148+ Bộ Màu LUT")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Recipes Drawer Sheet

struct RecipesSheetView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject var library: LUTLibrary
    @Environment(\.dismiss) private var dismiss
    @State private var newRecipeName = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Lưu thiết lập hiện tại thành công thức ăn ngay") {
                    HStack {
                        TextField("Tên công thức (vd: Cafe Chiều)", text: $newRecipeName)
                        Button("Lưu") {
                            camera.saveCurrentAsRecipe(name: newRecipeName)
                            newRecipeName = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.yellow)
                        .foregroundStyle(.black)
                        .disabled(newRecipeName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                Section("Công thức sẵn theo thể loại (1 chạm là chụp)") {
                    ForEach(library.recipes) { recipe in
                        Button {
                            camera.applyRecipe(recipe)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(recipe.name)
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                    Text("LUT: \(recipe.lutID) • \(Int(recipe.lutIntensity * 100))% • EV \(String(format: "%+.1f", recipe.evBias))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "wand.and.stars")
                                    .foregroundStyle(.yellow)
                            }
                        }
                    }
                    .onDelete { indexSet in
                        for idx in indexSet {
                            library.deleteRecipe(library.recipes[idx])
                        }
                    }
                }

                Section {
                    Text("© 2026 NDLPro Cam — Bản quyền thuộc về Nguyễn Đức Lương")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .navigationTitle("Công thức NDLPro Cam")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
