import SwiftUI

/// Full Native iOS Settings Screen for NDLPro Cam (persists preferences cleanly via UserDefaults).
struct AppSettingsView: View {
    @ObservedObject var camera: CameraManager
    @Environment(\.dismiss) private var dismiss

    @AppStorage("NDLProCam.CustomAuthorName") private var authorName: String = "Nguyễn Đức Lương"
    @State private var cacheClearedNotice = false

    private let goldTint = Color(hex: "#FFD60A")

    private var appVersion: String {
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.4.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "14"
        return "v\(ver) (Build \(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                // MARK: - 1. Ảnh & Chất Lượng
                Section("Chụp Ảnh & Khung Hình") {
                    Picker("Chất lượng ảnh", selection: $camera.captureQuality) {
                        Text("12MP HEIF (Nhanh)").tag(CaptureQuality.heif12)
                        Text("48MP HEIF (Siêu nét)").tag(CaptureQuality.heif48)
                        if camera.isProRAWSupported {
                            Text("Apple ProRAW + LUT").tag(CaptureQuality.proRAW)
                        }
                    }

                    Picker("Tỷ lệ khung hình", selection: $camera.aspectRatio) {
                        ForEach(AspectRatioOption.allCases) { ratio in
                            Text(ratio.rawValue).tag(ratio)
                        }
                    }

                    Picker("Lưới bố cục", selection: $camera.gridStyle) {
                        Text("Tắt").tag(GridStyle.off)
                        Text("Lưới 3×3 (Quy tắc 1/3)").tag(GridStyle.thirds)
                        Text("Tỷ lệ vàng (Phi)").tag(GridStyle.golden)
                    }

                    Picker("Khung ảnh EXIF", selection: $camera.frameStyle) {
                        ForEach(FrameStyle.allCases) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }

                    Toggle("Dấu ngày phim 90s ('26 12 18)", isOn: $camera.filmDateStampEnabled)
                        .tint(.orange)

                    HStack {
                        Text("Chữ ký bản quyền EXIF")
                        Spacer()
                        TextField("Nguyễn Đức Lương", text: $authorName)
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(goldTint)
                    }
                }

                // MARK: - 2. Quay Video 4K & Cinema Log
                Section("Quay Video 4K & Hệ Màu Log") {
                    Picker("Độ phân giải Video", selection: $camera.videoResolution) {
                        Text("1080p Full HD").tag(VideoResolution.hd1080)
                        Text("4K Ultra HD").tag(VideoResolution.uhd4K)
                    }

                    Picker("Tốc độ khung hình", selection: $camera.videoFPS) {
                        ForEach(VideoFrameRate.allCases) { fps in
                            Text(fps.label).tag(fps)
                        }
                    }

                    Toggle("Chống rung Video (OIS)", isOn: Binding(
                        get: { camera.stabilizationEnabled },
                        set: { _ in camera.toggleStabilization() }
                    ))
                    .tint(Color(hex: "#32ADE6"))

                    Toggle("View LUT khi quay Log", isOn: $camera.logViewLUTEnabled)
                        .tint(Color(hex: "#32ADE6"))
                }

                // MARK: - 3. Chân Dung & Trợ Lý AI
                Section("Chân Dung & Trợ Lý AI") {
                    Toggle("Trợ lý AI gợi ý LUT & Bố cục", isOn: Binding(
                        get: { camera.aiDirector.isEnabled },
                        set: { newVal in
                            camera.aiDirector.isEnabled = newVal
                            if !newVal { camera.aiDirector.reset() }
                        }
                    ))
                    .tint(Color(hex: "#32ADE6"))

                    Picker("Chất ống kính xóa phông", selection: $camera.portraitLensStyle) {
                        ForEach(PortraitLensStyle.allCases) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }

                    HStack {
                        Text("Khẩu độ chân dung")
                        Spacer()
                        Text(String(format: "ƒ/%.1f", camera.portraitAperture))
                            .font(.system(.subheadline, design: .monospaced).bold())
                            .foregroundStyle(goldTint)
                    }
                    Slider(value: $camera.portraitAperture, in: 1.2...8.0, step: 0.2)
                        .tint(goldTint)
                }

                // MARK: - 4. Điều Khiển & Thao Tác
                Section("Điều Khiển & Tiện Ích") {
                    Toggle("Bấm nút Âm lượng để chụp/quay", isOn: $camera.volumeShutterEnabled)
                        .tint(.green)

                    Toggle("Lật gương Camera trước (Selfie)", isOn: Binding(
                        get: { camera.mirrorFrontCamera },
                        set: { _ in camera.toggleMirrorFrontCamera() }
                    ))
                    .tint(.purple)

                    Toggle("Chế độ chuyên nghiệp (PRO)", isOn: $camera.isProMode)
                        .tint(goldTint)

                    Toggle("Cảnh báo cháy sáng (Zebra)", isOn: $camera.zebraStripesEnabled)
                        .tint(.red)
                }

                // MARK: - 5. Hiệu Năng & Bảo Trì
                Section("Bộ Nhớ & Khôi Phục") {
                    Button {
                        CubeLUTParser.shared.clearCache()
                        cacheClearedNotice = true
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                    } label: {
                        HStack {
                            Label("Dọn bộ nhớ đệm LUT (Giải phóng RAM)", systemImage: "memorychip")
                                .foregroundStyle(.white)
                            Spacer()
                            if cacheClearedNotice {
                                Text("Đã dọn ✓")
                                    .font(.caption.bold())
                                    .foregroundStyle(.green)
                            }
                        }
                    }

                    Button(role: .destructive) {
                        camera.resetAllSettingsToDefaults()
                        authorName = "Nguyễn Đức Lương"
                        camera.showToast("Đã khôi phục cài đặt mặc định")
                    } label: {
                        Label("Khôi phục cài đặt mặc định", systemImage: "arrow.counterclockwise")
                    }
                }

                // MARK: - 6. Thông Tin & Bản Quyền
                Section("Thông Tin Ứng Dụng") {
                    HStack {
                        Text("Phiên bản")
                        Spacer()
                        Text("NDLPro Cam \(appVersion)")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Kho màu tích hợp")
                        Spacer()
                        Text("\(max(0, camera.lutLibrary.presets.count - 1)) bộ 3D LUT • 8 hệ Log")
                            .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("© 2026 NDLPro Cam — Bản quyền thuộc về Nguyễn Đức Lương.")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                        Text("Thiết kế tối ưu riêng cho iPhone 15 Pro & iOS 27 Native Liquid Glass.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
            .navigationTitle("Cài Đặt NDLPro Cam")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") {
                        camera.savePreferences()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(goldTint)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
