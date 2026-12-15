import SwiftUI

struct OnlineLUTItem: Identifiable, Codable {
    let id: String
    let name: String
    let subtitle: String
    let category: String
    let fileName: String
    let accentHex: String
    let downloadURL: String
}

struct OnlineLUTCatalog: Codable {
    let updatedAt: String
    let luts: [OnlineLUTItem]
}

struct SideStoreSourceFeed: Codable {
    struct AppEntry: Codable {
        struct VersionEntry: Codable {
            let version: String
            let buildVersion: String
            let localizedDescription: String?
        }
        let versions: [VersionEntry]
    }
    let apps: [AppEntry]
}

/// In-app Online LUT Store (downloads new `.cube` filters over HTTPS with zero reinstall)
/// plus SideStore 1-tap update checker.
struct OnlineLUTStoreView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject var library: LUTLibrary
    @Environment(\.dismiss) private var dismiss

    @State private var items: [OnlineLUTItem] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var downloadingIDs: Set<String> = []
    @State private var latestVersionInfo: (version: String, build: Int, notes: String)?
    @State private var copiedSourceLink = false

    private let catalogURL = URL(string: "https://raw.githubusercontent.com/ndl1602/LuminaProCamera/main/online-luts/catalog.json")!
    private let sideStoreSourceURL = "https://raw.githubusercontent.com/ndl1602/LuminaProCamera/main/sidestore/apps.json"

    private var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.2.0"
    }

    private var currentBuild: Int {
        Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1") ?? 1
    }

    var body: some View {
        NavigationStack {
            List {
                // Section 1: SideStore Auto-Update Status
                Section("Cập nhật ứng dụng (SideStore)") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("NDLPro Cam v\(currentVersion) (Build \(currentBuild))", systemImage: "camera.aperture")
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                            Spacer()
                            if let latest = latestVersionInfo, latest.build > currentBuild {
                                Text("Có v\(latest.version)!")
                                    .font(.caption.bold())
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.yellow)
                                    .clipShape(Capsule())
                            } else if latestVersionInfo != nil {
                                Text("Mới nhất")
                                    .font(.caption.bold())
                                    .foregroundStyle(.green)
                            }
                        }

                        if let latest = latestVersionInfo, latest.build > currentBuild {
                            Text(latest.notes)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Button {
                                if let url = URL(string: "sidestore://") {
                                    UIApplication.shared.open(url)
                                }
                            } label: {
                                Label("Mở SideStore cập nhật ngay", systemImage: "arrow.down.circle.fill")
                                    .font(.subheadline.bold())
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.yellow)
                            .foregroundStyle(.black)
                        }

                        Button {
                            UIPasteboard.general.string = sideStoreSourceURL
                            copiedSourceLink = true
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        } label: {
                            Label(
                                copiedSourceLink ? "Đã copy link nguồn SideStore!" : "Copy link nguồn SideStore (apps.json)",
                                systemImage: copiedSourceLink ? "checkmark.circle.fill" : "doc.on.doc"
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(copiedSourceLink ? .green : .yellow)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 4)
                }

                // Section 2: Online LUT Store (Zero-Reinstall .cube Downloads)
                Section("Kho LUT Online (Tải dùng ngay, không cần cài lại app)") {
                    if isLoading {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Đang tải danh sách LUT mới nhất...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } else if let errorMessage {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(.orange)
                            Button("Thử lại") {
                                Task { await loadData() }
                            }
                        }
                    } else {
                        ForEach(items) { item in
                            let installed = library.presets.contains(where: { $0.id == item.id })
                            let isBusy = downloadingIDs.contains(item.id)

                            HStack(spacing: 12) {
                                Circle()
                                    .fill(Color(hex: item.accentHex))
                                    .frame(width: 14, height: 14)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.white)
                                    Text("\(item.category) • \(item.subtitle)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                if installed {
                                    Button("Dùng") {
                                        if let preset = library.presets.first(where: { $0.id == item.id }) {
                                            camera.selectedLUT = preset
                                            dismiss()
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(.green)
                                    .font(.caption.bold())
                                } else if isBusy {
                                    ProgressView()
                                } else {
                                    Button("Tải về") {
                                        Task { await downloadLUT(item) }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(.yellow)
                                    .foregroundStyle(.black)
                                    .font(.caption.bold())
                                }
                            }
                        }
                    }
                }
                // Section 3: Copyright & About
                Section("Thông tin bản quyền") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("NDLPro Cam — Pro 4K Log & 3D LUT Camera")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                        Text("© 2026 NDLPro Cam — Bản quyền thuộc về Nguyễn Đức Lương.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("Bảo lưu mọi quyền (All Rights Reserved).")
                            .font(.caption2)
                            .foregroundStyle(.secondary.opacity(0.8))
                    }
                    .padding(.vertical, 2)
                }
            }
            .navigationTitle("Kho LUT & Cập Nhật")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
            .task {
                await loadData()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func loadData() async {
        isLoading = true
        errorMessage = nil

        async let catalogFetch: () = fetchCatalog()
        async let updateFetch: () = checkSideStoreUpdate()
        _ = await (catalogFetch, updateFetch)

        isLoading = false
    }

    private func fetchCatalog() async {
        do {
            var req = URLRequest(url: catalogURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
            req.setValue("NDLProCam/\(currentVersion)", forHTTPHeaderField: "User-Agent")
            let (data, _) = try await URLSession.shared.data(for: req)
            let decoded = try JSONDecoder().decode(OnlineLUTCatalog.self, from: data)
            await MainActor.run {
                self.items = decoded.luts
            }
        } catch {
            await MainActor.run {
                self.errorMessage = "Không tải được Kho LUT Online (kiểm tra mạng Wi-Fi/4G)."
            }
        }
    }

    private func checkSideStoreUpdate() async {
        guard let url = URL(string: sideStoreSourceURL) else { return }
        do {
            let req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
            let (data, _) = try await URLSession.shared.data(for: req)
            let feed = try JSONDecoder().decode(SideStoreSourceFeed.self, from: data)
            if let newest = feed.apps.first?.versions.first,
               let buildInt = Int(newest.buildVersion) {
                await MainActor.run {
                    self.latestVersionInfo = (
                        version: newest.version,
                        build: buildInt,
                        notes: newest.localizedDescription ?? "Có bản cập nhật mới trên SideStore."
                    )
                }
            }
        } catch {}
    }

    private func downloadLUT(_ item: OnlineLUTItem) async {
        guard let url = URL(string: item.downloadURL) else { return }
        await MainActor.run { downloadingIDs.insert(item.id) }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let text = String(data: data, encoding: .utf8),
               let preset = library.installDownloadedLUT(item: item, cubeText: text) {
                await MainActor.run {
                    camera.selectedLUT = preset
                    camera.showToast("Đã tải & áp LUT: \(preset.name)")
                }
            }
        } catch {
            await MainActor.run {
                camera.showToast("Lỗi tải LUT \(item.name)")
            }
        }

        await MainActor.run { downloadingIDs.remove(item.id) }
    }
}
