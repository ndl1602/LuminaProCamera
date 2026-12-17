import SwiftUI

// MARK: - Curated Vietnamese Pose Coaching Library + Live Ghost Silhouette Guides

enum PoseSilhouetteKind: String, Codable {
    case standingFull
    case halfBodyTurn
    case cafeSeated
    case backlitMuse
    case coolStreet
    case coupleClose
}

struct PoseGuideItem: Identifiable, Equatable {
    let id: String
    let title: String
    let category: String
    let tip: String
    let cameraAngleTip: String
    let recommendedFocal: FocalLengthOption
    let recommendedLUTID: String
    let silhouette: PoseSilhouetteKind

    static let library: [PoseGuideItem] = [
        PoseGuideItem(
            id: "pose_full_tall",
            title: "Đứng nghiêng kéo chân dài",
            category: "Toàn thân",
            tip: "Xoay vai 45°, chân trước bước nhẹ hướng về camera, 1 tay chạm nhẹ tóc hoặc túi áo.",
            cameraAngleTip: "Hạ máy ngang eo hơi chếch lên, chân mẫu sát mép dưới khung hình.",
            recommendedFocal: .mm24,
            recommendedLUTID: "street_fashion_chic",
            silhouette: .standingFull
        ),
        PoseGuideItem(
            id: "pose_half_portrait",
            title: "Chân dung góc nghiêng 3/4",
            category: "Chân dung",
            tip: "Đứng nghiêng người, quay mặt nhìn qua vai về ống kính, cằm hơi hạ 5° giúp mặt V-line.",
            cameraAngleTip: "Chuyển sang CHÂN DUNG 48mm hoặc 77mm, đặt mắt ngang vạch 1/3 trên.",
            recommendedFocal: .mm48,
            recommendedLUTID: "peach_milk_portrait",
            silhouette: .halfBodyTurn
        ),
        PoseGuideItem(
            id: "pose_cafe_sit",
            title: "Ngồi quán Cafe tự nhiên",
            category: "Quán Cafe",
            tip: "Tựa nhẹ khuỷu tay lên bàn, 1 tay nâng ly cafe hoặc chống nhẹ cằm, nhìn ra cửa sổ.",
            cameraAngleTip: "Đặt ly nước ở tiền cảnh tạo độ sâu, dùng 48mm f/1.8 xóa phông mềm.",
            recommendedFocal: .mm48,
            recommendedLUTID: "cafe_portrait_warm",
            silhouette: .cafeSeated
        ),
        PoseGuideItem(
            id: "pose_backlit_muse",
            title: "Nàng thơ ngược nắng chiều",
            category: "Ngược nắng",
            tip: "Quay lưng 70% về phía mặt trời để ánh nắng viền tóc phát sáng, giơ tay che nắng nhẹ.",
            cameraAngleTip: "Tăng nhẹ +0.3 EV, chọn LUT 'Ngược Nắng Tóc Phát Sáng' để mặt vẫn hồng mịn.",
            recommendedFocal: .mm77,
            recommendedLUTID: "sunlight_backlit_hair",
            silhouette: .backlitMuse
        ),
        PoseGuideItem(
            id: "pose_street_walk",
            title: "Bước đi tự nhiên (Candid)",
            category: "Đường phố",
            tip: "Đi chậm tự nhiên nhìn ngang phố hoặc cúi cười nhẹ, không cần nhìn thẳng ống kính.",
            cameraAngleTip: "Chụp ở 35mm, đặt chủ thể lệch 1/3 khung để lấy chiều sâu con phố.",
            recommendedFocal: .mm35,
            recommendedLUTID: "fuji_classic_chrome",
            silhouette: .coolStreet
        ),
        PoseGuideItem(
            id: "pose_men_cool",
            title: "Nam tính tựa tường ngầu",
            category: "Nam tính",
            tip: "Tựa nhẹ 1 vai vào tường/lan can, 1 tay đút túi quần, mắt nhìn lệch ống kính đầy thần thái.",
            cameraAngleTip: "Dùng 48mm hoặc 77mm, thử màu 'GQ Crisp Portrait' hoặc 'Leica M11'.",
            recommendedFocal: .mm48,
            recommendedLUTID: "gq_crisp_contrast",
            silhouette: .coolStreet
        ),
        PoseGuideItem(
            id: "pose_couple_warm",
            title: "Chụp đôi ấm áp tự nhiên",
            category: "Cặp đôi",
            tip: "Hai người đứng sát vai hướng mặt về nhau cười nói, 1 người tựa nhẹ đầu vào vai người kia.",
            cameraAngleTip: "Dùng 35mm hoặc 48mm để lấy cả 2 người rõ nét mà hậu cảnh vẫn xóa phông.",
            recommendedFocal: .mm35,
            recommendedLUTID: "kodak_portra_400",
            silhouette: .coupleClose
        ),
        PoseGuideItem(
            id: "pose_korean_studio",
            title: "Cận mặt Profile Hàn Quốc",
            category: "Chân dung",
            tip: "Xoay vai nhẹ, mắt nhìn thẳng ống kính, thả lỏng môi cười mỉm tự nhiên.",
            cameraAngleTip: "Giữ máy ngang tầm mắt (không chụp từ dưới lên), chọn 77mm cho mặt chuẩn tỷ lệ.",
            recommendedFocal: .mm77,
            recommendedLUTID: "korean_studio_soft",
            silhouette: .halfBodyTurn
        )
    ]
}

// MARK: - Translucent Golden Ghost Silhouette Drawn Directly Over Live Viewfinder

struct PoseSilhouetteOverlay: View {
    let pose: PoseGuideItem

    private let goldLine = Color(hex: "#FFD60A").opacity(0.68)

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                // Rule-of-thirds golden eye-line guide
                Path { p in
                    p.move(to: CGPoint(x: w * 0.12, y: h * 0.30))
                    p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.30))
                }
                .stroke(Color.white.opacity(0.24), style: StrokeStyle(lineWidth: 0.8, dash: [5, 5]))

                Canvas { ctx, size in
                    let strokeStyle = StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round, dash: [7, 5])
                    let path = silhouettePath(for: pose.silhouette, in: size)
                    ctx.stroke(path, with: .color(goldLine), style: strokeStyle)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func silhouettePath(for kind: PoseSilhouetteKind, in size: CGSize) -> Path {
        let w = size.width
        let h = size.height
        var p = Path()

        switch kind {
        case .halfBodyTurn, .backlitMuse:
            // Classic 3/4 portrait head & sloped shoulders centered at upper third
            p.addEllipse(in: CGRect(x: w * 0.39, y: h * 0.19, width: w * 0.22, height: h * 0.20))
            // Neck + graceful curved shoulders
            p.move(to: CGPoint(x: w * 0.46, y: h * 0.39))
            p.addQuadCurve(to: CGPoint(x: w * 0.18, y: h * 0.56), control: CGPoint(x: w * 0.32, y: h * 0.44))
            p.addLine(to: CGPoint(x: w * 0.14, y: h * 0.90))
            p.move(to: CGPoint(x: w * 0.54, y: h * 0.39))
            p.addQuadCurve(to: CGPoint(x: w * 0.82, y: h * 0.58), control: CGPoint(x: w * 0.69, y: h * 0.45))
            p.addLine(to: CGPoint(x: w * 0.86, y: h * 0.90))
            if kind == .backlitMuse {
                // Raised graceful hand touching hair / blocking sun
                p.move(to: CGPoint(x: w * 0.78, y: h * 0.56))
                p.addQuadCurve(to: CGPoint(x: w * 0.63, y: h * 0.29), control: CGPoint(x: w * 0.83, y: h * 0.36))
            }

        case .standingFull:
            // Full body standing slightly angled (legs reaching near bottom edge for tall proportion)
            p.addEllipse(in: CGRect(x: w * 0.43, y: h * 0.15, width: w * 0.14, height: h * 0.12))
            // Torso
            p.move(to: CGPoint(x: w * 0.34, y: h * 0.31))
            p.addQuadCurve(to: CGPoint(x: w * 0.64, y: h * 0.32), control: CGPoint(x: w * 0.49, y: h * 0.27))
            p.addLine(to: CGPoint(x: w * 0.60, y: h * 0.55))
            p.addLine(to: CGPoint(x: w * 0.39, y: h * 0.55))
            p.closeSubpath()
            // Legs (front leg extended forward slightly)
            p.move(to: CGPoint(x: w * 0.42, y: h * 0.55))
            p.addLine(to: CGPoint(x: w * 0.38, y: h * 0.92))
            p.move(to: CGPoint(x: w * 0.57, y: h * 0.55))
            p.addLine(to: CGPoint(x: w * 0.64, y: h * 0.94))

        case .cafeSeated:
            // Seated slightly off-center + table line
            p.addEllipse(in: CGRect(x: w * 0.36, y: h * 0.20, width: w * 0.20, height: h * 0.17))
            p.move(to: CGPoint(x: w * 0.42, y: h * 0.37))
            p.addQuadCurve(to: CGPoint(x: w * 0.22, y: h * 0.58), control: CGPoint(x: w * 0.28, y: h * 0.44))
            p.addLine(to: CGPoint(x: w * 0.34, y: h * 0.72))
            p.move(to: CGPoint(x: w * 0.52, y: h * 0.37))
            p.addQuadCurve(to: CGPoint(x: w * 0.68, y: h * 0.62), control: CGPoint(x: w * 0.65, y: h * 0.45))
            // Cafe table edge + coffee cup hint
            p.move(to: CGPoint(x: w * 0.08, y: h * 0.73))
            p.addLine(to: CGPoint(x: w * 0.92, y: h * 0.73))
            p.addRoundedRect(in: CGRect(x: w * 0.68, y: h * 0.62, width: w * 0.11, height: h * 0.11), cornerSize: CGSize(width: 6, height: 6))

        case .coolStreet:
            // Confident slightly tilted lean off-center at rule-of-thirds
            p.addEllipse(in: CGRect(x: w * 0.48, y: h * 0.18, width: w * 0.17, height: h * 0.15))
            p.move(to: CGPoint(x: w * 0.53, y: h * 0.33))
            p.addQuadCurve(to: CGPoint(x: w * 0.30, y: h * 0.48), control: CGPoint(x: w * 0.38, y: h * 0.36))
            p.addLine(to: CGPoint(x: w * 0.34, y: h * 0.88))
            p.move(to: CGPoint(x: w * 0.61, y: h * 0.33))
            p.addQuadCurve(to: CGPoint(x: w * 0.80, y: h * 0.50), control: CGPoint(x: w * 0.74, y: h * 0.38))
            p.addLine(to: CGPoint(x: w * 0.74, y: h * 0.88))

        case .coupleClose:
            // Two overlapping heads leaning close together
            p.addEllipse(in: CGRect(x: w * 0.27, y: h * 0.22, width: w * 0.19, height: h * 0.17))
            p.addEllipse(in: CGRect(x: w * 0.51, y: h * 0.25, width: w * 0.18, height: h * 0.16))
            p.move(to: CGPoint(x: w * 0.31, y: h * 0.39))
            p.addQuadCurve(to: CGPoint(x: w * 0.14, y: h * 0.85), control: CGPoint(x: w * 0.15, y: h * 0.52))
            p.move(to: CGPoint(x: w * 0.65, y: h * 0.41))
            p.addQuadCurve(to: CGPoint(x: w * 0.85, y: h * 0.85), control: CGPoint(x: w * 0.84, y: h * 0.54))
        }

        return p
    }
}

// MARK: - AI Pose Coach Picker Sheet

struct AIPoseCoachSheetView: View {
    @ObservedObject var camera: CameraManager
    @Binding var activePose: PoseGuideItem?
    @Environment(\.dismiss) private var dismiss

    private let goldTint = Color(hex: "#FFD60A")

    var body: some View {
        NavigationStack {
            List {
                if activePose != nil {
                    Section {
                        Button(role: .destructive) {
                            activePose = nil
                            dismiss()
                        } label: {
                            Label("Tắt khung gợi ý dáng trên màn hình", systemImage: "eye.slash")
                                .font(.subheadline.bold())
                        }
                    }
                }

                Section("Chọn dáng chụp — Hiện khung bóng mờ + gợi ý góc máy") {
                    ForEach(PoseGuideItem.library) { item in
                        let selected = (activePose?.id == item.id)
                        Button {
                            activePose = item
                            camera.setFocalLength(item.recommendedFocal)
                            if let preset = camera.lutLibrary.presets.first(where: { $0.id == item.recommendedLUTID }) {
                                camera.selectedLUT = preset
                            }
                            camera.showToast("Dáng: \(item.title) • \(item.recommendedFocal.label)")
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(item.title)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(selected ? goldTint : .white)
                                    Spacer()
                                    Text("\(item.category) • \(item.recommendedFocal.label)")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2.5)
                                        .background(selected ? goldTint : Color.white.opacity(0.8))
                                        .clipShape(Capsule())
                                }
                                Text("🧍 Dáng: \(item.tip)")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.85))
                                Text("📷 Góc máy: \(item.cameraAngleTip)")
                                    .font(.caption2)
                                    .foregroundStyle(goldTint.opacity(0.9))
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .navigationTitle("AI Gợi Ý Dáng Chụp")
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
