import SwiftUI
import UniformTypeIdentifiers

/// Horizontal Film-Strip LUT Selector with real-time intensity slider and `.cube` importer.
struct LUTStripView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject var library: LUTLibrary
    @State private var isImportingCube = false
    @State private var showOnlineStore = false

    var body: some View {
        VStack(spacing: 8) {
            // Intensity bar when a LUT is active
            if camera.selectedLUT.fileName != nil {
                HStack(spacing: 8) {
                    Text(camera.selectedLUT.name.uppercased())
                        .font(.system(size: 10, weight: .bold))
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
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 34, alignment: .trailing)
                }
                .padding(.horizontal, 14)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    // Online LUT Store & Update Checker button
                    Button {
                        showOnlineStore = true
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "icloud.and.arrow.down.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.cyan)
                            Text("Kho LUT")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(.white.opacity(0.9))
                        }
                        .frame(width: 54, height: 46)
                        .background(Color.cyan.opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(Color.cyan.opacity(0.45), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)

                    // Import Custom .cube button
                    Button {
                        isImportingCube = true
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 15))
                                .foregroundStyle(.yellow)
                            Text(".cube")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                        .frame(width: 52, height: 46)
                        .background(Color.white.opacity(0.09))
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(Color.yellow.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        )
                    }
                    .buttonStyle(.plain)

                    ForEach(library.presets) { preset in
                        let isSelected = camera.selectedLUT.id == preset.id
                        Button {
                            camera.selectedLUT = preset
                            UISelectionFeedbackGenerator().selectionChanged()
                        } label: {
                            VStack(spacing: 2) {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(preset.accentColor)
                                        .frame(width: 6, height: 6)
                                    Text(preset.category.uppercased())
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(isSelected ? .black.opacity(0.75) : .white.opacity(0.55))
                                }
                                Text(preset.name)
                                    .font(.system(size: 11, weight: .bold))
                                    .lineLimit(1)
                                    .foregroundStyle(isSelected ? .black : .white)
                                Text(preset.subtitle)
                                    .font(.system(size: 8.5))
                                    .lineLimit(1)
                                    .foregroundStyle(isSelected ? .black.opacity(0.7) : .white.opacity(0.55))
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 46)
                            .background(isSelected ? Color.white : Color.white.opacity(0.09))
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(isSelected ? preset.accentColor : Color.white.opacity(0.12), lineWidth: isSelected ? 2 : 0.8)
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

                Section("Công thức sẵn có (1 chạm là chụp)") {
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
            }
            .navigationTitle("Công thức màu (Recipes)")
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
