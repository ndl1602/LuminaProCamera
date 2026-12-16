import SwiftUI

/// Dedicated Cinema Log Profile selector (8 Cinema Log Curves + Monitoring View LUT toggle).
struct LogProfileSheetView: View {
    @ObservedObject var camera: CameraManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if camera.logProfile != .off {
                    Section {
                        Toggle(isOn: $camera.logViewLUTEnabled) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("View LUT (Giám sát màu trên màn hình)")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.white)
                                Text("Màn hình hiển thị màu LUT đẹp dễ căn sáng, nhưng file Video 4K / Ảnh lưu ra vẫn là LOG phẳng gốc.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tint(.cyan)
                    } header: {
                        Text("Chế độ màn hình giám sát (Cinema Monitor)")
                    }
                }

                Section("Chọn hệ màu Log (Dùng cho cả Video 4K & Ảnh)") {
                    ForEach(CinemaLogProfile.allCases) { profile in
                        let selected = camera.logProfile == profile
                        Button {
                            camera.selectLogProfile(profile)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Text(profile.shortBadge)
                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                    .foregroundStyle(profile == .off ? .white : .black)
                                    .frame(width: 58, height: 26)
                                    .background(profile == .off ? Color.white.opacity(0.16) : (selected ? Color.yellow : Color.cyan))
                                    .clipShape(Capsule())

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(profile == .off ? "Tắt Log (Màu chuẩn ăn ngay)" : profile.rawValue)
                                            .font(.subheadline.bold())
                                            .foregroundStyle(.white)
                                        if profile == .appleLog && camera.isHardwareAppleLogActive {
                                            Text("CẢM BIẾN GỐC")
                                                .font(.system(size: 8, weight: .heavy))
                                                .foregroundStyle(.black)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 2)
                                                .background(Color.green)
                                                .clipShape(Capsule())
                                        }
                                    }
                                    Text(profile.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                if selected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.yellow)
                                        .font(.title3)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section {
                    Text("Mẹo hậu kỳ: Nếu chỉnh nhanh trên điện thoại (CapCut / VN), chọn DJI D-Log M. Nếu dựng chuyên sâu trên DaVinci Resolve / Premiere, chọn Apple Log, Sony S-Log3 hoặc ARRI LogC4.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Hệ Màu Cinema Log")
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
