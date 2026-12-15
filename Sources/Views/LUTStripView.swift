import SwiftUI
import UniformTypeIdentifiers

/// Categorized Film-Strip LUT Selector with Vietnamese photography genre tabs,
/// smart shooting hints, real-time intensity slider, `.cube` importer, and Online LUT Store.
struct LUTStripView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject var library: LUTLibrary
    @State private var isImportingCube = false
    @State private var showOnlineStore = false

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

            // 2. Categorized Genre Tabs (Chân dung / Trời & Cảnh / Đường phố / Cafe / Đêm / Điện ảnh / Đen trắng)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(LUTCategory.allCases) { genre in
                        let active = camera.selectedGenre == genre
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                camera.selectedGenre = genre
                            }
                            UISelectionFeedbackGenerator().selectionChanged()
                            if genre != .all {
                                camera.showToast("\(genre.rawValue): \(genre.guideHint)")
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: genre.icon)
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(genre.rawValue)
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
                        // Online LUT Store & Update Checker button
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

                        // Import Custom .cube button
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
