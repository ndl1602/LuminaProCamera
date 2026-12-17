import SwiftUI

// MARK: - 20 Curated Vietnamese Photography Poses across 7 Categories + Ghost Silhouettes

enum PoseCategory: String, CaseIterable, Identifiable {
    case all = "Tất cả"
    case fullBody = "Toàn thân"
    case portrait = "Chân dung"
    case cafe = "Quán Cafe"
    case sunBeach = "Nắng & Biển"
    case men = "Nam tính"
    case couple = "Cặp đôi"

    var id: String { rawValue }
}

enum PoseSilhouetteKind: String, Codable {
    case standingFull
    case walkingCandid
    case lookBackOverShoulder
    case balconyLean
    case halfBodyTurn
    case handOnChin
    case cafeSeated
    case coffeeHalfFace
    case backlitMuse
    case beachOpenArms
    case beachSeated
    case coolStreet
    case stairsLowAngle
    case coupleClose
    case coupleFollowMe
}

struct PoseGuideItem: Identifiable, Equatable {
    let id: String
    let title: String
    let category: PoseCategory
    let tip: String
    let cameraAngleTip: String
    let recommendedFocal: FocalLengthOption
    let recommendedLUTID: String
    let silhouette: PoseSilhouetteKind

    static let library: [PoseGuideItem] = [
        // MARK: Toàn thân (4)
        PoseGuideItem(
            id: "pose_full_tall",
            title: "Đứng nghiêng kéo chân dài",
            category: .fullBody,
            tip: "Xoay vai 45°, chân trước bước nhẹ về phía ống kính, 1 tay chạm nhẹ tóc hoặc túi áo.",
            cameraAngleTip: "Hạ máy ngang eo hơi chếch lên, chân mẫu sát mép dưới khung hình.",
            recommendedFocal: .mm24,
            recommendedLUTID: "street_fashion_chic",
            silhouette: .standingFull
        ),
        PoseGuideItem(
            id: "pose_street_walk",
            title: "Bước đi tự nhiên (Candid)",
            category: .fullBody,
            tip: "Đi chậm tự nhiên nhìn ngang phố hoặc cúi cười nhẹ, vung tay thoải mái không gồng.",
            cameraAngleTip: "Dùng 35mm, đặt chủ thể ở vạch 1/3 trái/phải để mở rộng chiều sâu đường phố.",
            recommendedFocal: .mm35,
            recommendedLUTID: "fuji_classic_chrome",
            silhouette: .walkingCandid
        ),
        PoseGuideItem(
            id: "pose_look_back",
            title: "Quay lưng ngoái đầu nhìn lại",
            category: .fullBody,
            tip: "Đứng quay lưng 80% về camera rồi ngoái mặt nhìn qua vai mỉm cười nhẹ.",
            cameraAngleTip: "Dùng 48mm lấy từ đầu gối trở lên, hậu cảnh phố hoặc cây xanh xóa phông.",
            recommendedFocal: .mm48,
            recommendedLUTID: "japanese_film_girl",
            silhouette: .lookBackOverShoulder
        ),
        PoseGuideItem(
            id: "pose_balcony_lean",
            title: "Tựa lan can / Ban công chill",
            category: .fullBody,
            tip: "Tựa khuỷu tay lên lan can, 1 chân bắt chéo nhẹ trước chân kia, mắt nhìn xa xăm.",
            cameraAngleTip: "Chụp góc nghiêng 30° dọc theo lan can để tạo đường dẫn hút mắt.",
            recommendedFocal: .mm35,
            recommendedLUTID: "tokyo_airy",
            silhouette: .balconyLean
        ),

        // MARK: Chân dung (4)
        PoseGuideItem(
            id: "pose_half_portrait",
            title: "Chân dung góc nghiêng 3/4 V-Line",
            category: .portrait,
            tip: "Đứng nghiêng người, xoay mặt 3/4 nhìn về ống kính, cằm hơi hạ 5° giúp mặt thon gọn.",
            cameraAngleTip: "Bật CHÂN DUNG 48mm hoặc 77mm, đặt mắt ngay đường vạch 1/3 trên.",
            recommendedFocal: .mm48,
            recommendedLUTID: "peach_milk_portrait",
            silhouette: .halfBodyTurn
        ),
        PoseGuideItem(
            id: "pose_korean_studio",
            title: "Cận mặt Profile Hàn Quốc",
            category: .portrait,
            tip: "Xoay vai nhẹ, mắt nhìn thẳng ống kính, thả lỏng môi cười mỉm tự tin.",
            cameraAngleTip: "Giữ máy ngang tầm mắt, dùng tiêu cự 77mm cho tỷ lệ khuôn mặt chuẩn nhất.",
            recommendedFocal: .mm77,
            recommendedLUTID: "korean_studio_soft",
            silhouette: .halfBodyTurn
        ),
        PoseGuideItem(
            id: "pose_hand_chin",
            title: "Tay chạm nhẹ cằm / má dịu dàng",
            category: .portrait,
            tip: "Đưa các đầu ngón tay chạm thật khẽ lên má hoặc cằm (không tỳ mạnh làm biến dạng má).",
            cameraAngleTip: "Chụp cận 48mm–77mm f/1.8, chọn màu 'Porcelain Da Sứ' hoặc 'Peach Milk'.",
            recommendedFocal: .mm77,
            recommendedLUTID: "porcelain_fair_skin",
            silhouette: .handOnChin
        ),
        PoseGuideItem(
            id: "pose_shoulder_glance",
            title: "Nhìn qua vai thần thái tạp chí",
            category: .portrait,
            tip: "Đẩy vai trước hơi cao lên gần cằm, ánh mắt sắc nhìn thẳng vào ống kính.",
            cameraAngleTip: "Dùng 77mm, bật ánh sáng nghiêng 1 bên mặt để nổi khối chuẩn Vogue.",
            recommendedFocal: .mm77,
            recommendedLUTID: "vogue_editorial",
            silhouette: .lookBackOverShoulder
        ),

        // MARK: Quán Cafe (3)
        PoseGuideItem(
            id: "pose_cafe_sit",
            title: "Ngồi quán Cafe nhìn ra cửa sổ",
            category: .cafe,
            tip: "Tựa khuỷu tay lên bàn, chống cằm nhẹ nhìn ra hướng có ánh nắng cửa sổ.",
            cameraAngleTip: "Đặt ly nước ở tiền cảnh làm mờ tự nhiên, dùng 48mm f/1.8.",
            recommendedFocal: .mm48,
            recommendedLUTID: "cafe_portrait_warm",
            silhouette: .cafeSeated
        ),
        PoseGuideItem(
            id: "pose_coffee_half",
            title: "Nâng ly Cafe che nhẹ góc mặt",
            category: .cafe,
            tip: "Cầm ly cafe/trà đưa gần môi như sắp uống, mắt liếc nhẹ qua mép ly cười mỉm.",
            cameraAngleTip: "Giữ máy ngang tầm mắt, chọn LUT 'Matcha Latte' hoặc 'Sài Gòn Cafe Sáng'.",
            recommendedFocal: .mm48,
            recommendedLUTID: "saigon_coffee_morning",
            silhouette: .coffeeHalfFace
        ),
        PoseGuideItem(
            id: "pose_cafe_book",
            title: "Đọc sách / Làm việc góc quán",
            category: .cafe,
            tip: "Cúi đầu nhìn vào cuốn sách hoặc laptop, tay lật nhẹ trang tạo cảm giác tự nhiên.",
            cameraAngleTip: "Chụp góc chếch 45° từ cạnh bàn, tiêu cự 35mm lấy trọn không gian quán.",
            recommendedFocal: .mm35,
            recommendedLUTID: "paris_cafe_film",
            silhouette: .cafeSeated
        ),

        // MARK: Nắng & Biển (3)
        PoseGuideItem(
            id: "pose_backlit_muse",
            title: "Nàng thơ ngược nắng chiều",
            category: .sunBeach,
            tip: "Quay lưng 70% về phía mặt trời để ánh nắng viền tóc phát sáng, giơ tay che nắng nhẹ.",
            cameraAngleTip: "Vuốt tăng +0.3 EV trên khung ngắm để khuôn mặt sáng hồng không bị tối.",
            recommendedFocal: .mm77,
            recommendedLUTID: "sunlight_backlit_hair",
            silhouette: .backlitMuse
        ),
        PoseGuideItem(
            id: "pose_beach_arms",
            title: "Giang tay đón gió biển tự do",
            category: .sunBeach,
            tip: "Dang nhẹ hai tay đón gió, ngửa mặt nhắm mắt tận hưởng hoặc xoay váy nhẹ.",
            cameraAngleTip: "Dùng 24mm đặt đường chân trời biển ở vạch 1/3 dưới khung hình.",
            recommendedFocal: .mm24,
            recommendedLUTID: "okinawa_clear_sea",
            silhouette: .beachOpenArms
        ),
        PoseGuideItem(
            id: "pose_beach_sit",
            title: "Ngồi bãi cát ngắm hoàng hôn",
            category: .sunBeach,
            tip: "Ngồi co 1 gối hướng ra biển, 2 tay chống nhẹ ra sau cát, quay nghiêng mặt về máy.",
            cameraAngleTip: "Hạ thấp máy gần mặt cát để biển và bầu trời hoàng hôn bao trọn hậu cảnh.",
            recommendedFocal: .mm35,
            recommendedLUTID: "bali_sunset_glow",
            silhouette: .beachSeated
        ),

        // MARK: Nam tính (3)
        PoseGuideItem(
            id: "pose_men_cool",
            title: "Nam tính tựa tường đút túi quần",
            category: .men,
            tip: "Tựa 1 vai vào tường/cột, 1 tay đút túi quần, mắt nhìn lệch ống kính đầy thần thái.",
            cameraAngleTip: "Dùng 48mm hoặc 77mm, chọn 'GQ Crisp Portrait' hoặc 'Leica M11'.",
            recommendedFocal: .mm48,
            recommendedLUTID: "gq_crisp_contrast",
            silhouette: .coolStreet
        ),
        PoseGuideItem(
            id: "pose_men_watch",
            title: "Chỉnh cổ áo / Xem đồng hồ lịch lãm",
            category: .men,
            tip: "Cúi nhẹ mắt nhìn xuống tay chỉnh cổ tay áo sơ mi hoặc đồng hồ, dáng đứng thẳng vai.",
            cameraAngleTip: "Chụp bán thân 48mm f/1.8 xóa phông mạnh giúp nổi bật trang phục.",
            recommendedFocal: .mm48,
            recommendedLUTID: "leica_look_m11",
            silhouette: .halfBodyTurn
        ),
        PoseGuideItem(
            id: "pose_men_stairs",
            title: "Ngồi bậc thang góc thấp cực ngầu",
            category: .men,
            tip: "Ngồi thoải mái trên bậc thang, 1 chân duỗi bậc dưới, 1 chân co chống khuỷu tay lên gối.",
            cameraAngleTip: "Hạ máy thấp hơn đầu gối góc 24mm–28mm để tôn dáng cao & mạnh mẽ.",
            recommendedFocal: .mm28,
            recommendedLUTID: "sony_street_grit",
            silhouette: .stairsLowAngle
        ),

        // MARK: Cặp đôi (3)
        PoseGuideItem(
            id: "pose_couple_warm",
            title: "Chụp đôi tựa vai ấm áp",
            category: .couple,
            tip: "Đứng sát vai nhau, 1 người tựa nhẹ đầu lên vai người kia, cùng nhìn 1 hướng mỉm cười.",
            cameraAngleTip: "Dùng 48mm để 2 khuôn mặt sát gần nhau hơn & xóa phông nền mơ màng.",
            recommendedFocal: .mm48,
            recommendedLUTID: "kodak_portra_400",
            silhouette: .coupleClose
        ),
        PoseGuideItem(
            id: "pose_couple_follow",
            title: "Nắm tay dắt nhau đi (Follow Me)",
            category: .couple,
            tip: "Người phía trước quay lại nắm tay kéo người chụp đi về phía cảnh đẹp phía trước.",
            cameraAngleTip: "Chụp góc rộng 24mm để thấy trọn cánh tay dẫn vào khung cảnh rộng lớn.",
            recommendedFocal: .mm24,
            recommendedLUTID: "golden_hour",
            silhouette: .coupleFollowMe
        ),
        PoseGuideItem(
            id: "pose_couple_laugh",
            title: "Nhìn nhau cười rạng rỡ tự nhiên",
            category: .couple,
            tip: "Hai người xoay mặt đối diện nhau nói chuyện cười tự nhiên, quên hẳn ống kính đi.",
            cameraAngleTip: "Dùng 48mm hoặc 77mm chụp liên tục khoảnh khắc cười đẹp nhất.",
            recommendedFocal: .mm48,
            recommendedLUTID: "ethereal_white_wedding",
            silhouette: .coupleClose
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
                Path { p in
                    p.move(to: CGPoint(x: w * 0.12, y: h * 0.30))
                    p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.30))
                }
                .stroke(Color.white.opacity(0.22), style: StrokeStyle(lineWidth: 0.8, dash: [5, 5]))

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
        case .halfBodyTurn, .backlitMuse, .handOnChin, .lookBackOverShoulder:
            p.addEllipse(in: CGRect(x: w * 0.39, y: h * 0.19, width: w * 0.22, height: h * 0.20))
            p.move(to: CGPoint(x: w * 0.46, y: h * 0.39))
            p.addQuadCurve(to: CGPoint(x: w * 0.18, y: h * 0.56), control: CGPoint(x: w * 0.32, y: h * 0.44))
            p.addLine(to: CGPoint(x: w * 0.14, y: h * 0.90))
            p.move(to: CGPoint(x: w * 0.54, y: h * 0.39))
            p.addQuadCurve(to: CGPoint(x: w * 0.82, y: h * 0.58), control: CGPoint(x: w * 0.69, y: h * 0.45))
            p.addLine(to: CGPoint(x: w * 0.86, y: h * 0.90))
            if kind == .backlitMuse {
                p.move(to: CGPoint(x: w * 0.78, y: h * 0.56))
                p.addQuadCurve(to: CGPoint(x: w * 0.63, y: h * 0.29), control: CGPoint(x: w * 0.83, y: h * 0.36))
            } else if kind == .handOnChin {
                p.move(to: CGPoint(x: w * 0.24, y: h * 0.64))
                p.addQuadCurve(to: CGPoint(x: w * 0.44, y: h * 0.36), control: CGPoint(x: w * 0.28, y: h * 0.45))
            }

        case .standingFull, .walkingCandid:
            p.addEllipse(in: CGRect(x: w * 0.43, y: h * 0.15, width: w * 0.14, height: h * 0.12))
            p.move(to: CGPoint(x: w * 0.34, y: h * 0.31))
            p.addQuadCurve(to: CGPoint(x: w * 0.64, y: h * 0.32), control: CGPoint(x: w * 0.49, y: h * 0.27))
            p.addLine(to: CGPoint(x: w * 0.60, y: h * 0.55))
            p.addLine(to: CGPoint(x: w * 0.39, y: h * 0.55))
            p.closeSubpath()
            p.move(to: CGPoint(x: w * 0.42, y: h * 0.55))
            p.addLine(to: CGPoint(x: kind == .walkingCandid ? w * 0.32 : w * 0.38, y: h * 0.92))
            p.move(to: CGPoint(x: w * 0.57, y: h * 0.55))
            p.addLine(to: CGPoint(x: kind == .walkingCandid ? w * 0.68 : w * 0.64, y: h * 0.94))

        case .beachOpenArms:
            p.addEllipse(in: CGRect(x: w * 0.43, y: h * 0.22, width: w * 0.14, height: h * 0.12))
            p.move(to: CGPoint(x: w * 0.12, y: h * 0.32))
            p.addQuadCurve(to: CGPoint(x: w * 0.88, y: h * 0.32), control: CGPoint(x: w * 0.50, y: h * 0.40))
            p.move(to: CGPoint(x: w * 0.42, y: h * 0.37))
            p.addLine(to: CGPoint(x: w * 0.36, y: h * 0.88))
            p.move(to: CGPoint(x: w * 0.58, y: h * 0.37))
            p.addLine(to: CGPoint(x: w * 0.64, y: h * 0.88))
            // Horizon line at bottom third
            p.move(to: CGPoint(x: w * 0.05, y: h * 0.68))
            p.addLine(to: CGPoint(x: w * 0.95, y: h * 0.68))

        case .balconyLean:
            p.addEllipse(in: CGRect(x: w * 0.42, y: h * 0.20, width: w * 0.16, height: h * 0.14))
            p.move(to: CGPoint(x: w * 0.34, y: h * 0.37))
            p.addLine(to: CGPoint(x: w * 0.64, y: h * 0.37))
            p.addLine(to: CGPoint(x: w * 0.58, y: h * 0.88))
            p.move(to: CGPoint(x: w * 0.36, y: h * 0.37))
            p.addLine(to: CGPoint(x: w * 0.42, y: h * 0.88))
            // Diagonal balcony railing leading line
            p.move(to: CGPoint(x: w * 0.05, y: h * 0.62))
            p.addLine(to: CGPoint(x: w * 0.95, y: h * 0.48))

        case .cafeSeated, .coffeeHalfFace:
            p.addEllipse(in: CGRect(x: w * 0.36, y: h * 0.20, width: w * 0.20, height: h * 0.17))
            p.move(to: CGPoint(x: w * 0.42, y: h * 0.37))
            p.addQuadCurve(to: CGPoint(x: w * 0.22, y: h * 0.58), control: CGPoint(x: w * 0.28, y: h * 0.44))
            p.addLine(to: CGPoint(x: w * 0.34, y: h * 0.72))
            p.move(to: CGPoint(x: w * 0.52, y: h * 0.37))
            p.addQuadCurve(to: CGPoint(x: w * 0.68, y: h * 0.62), control: CGPoint(x: w * 0.65, y: h * 0.45))
            p.move(to: CGPoint(x: w * 0.08, y: h * 0.73))
            p.addLine(to: CGPoint(x: w * 0.92, y: h * 0.73))
            let cupY = kind == .coffeeHalfFace ? h * 0.32 : h * 0.62
            let cupX = kind == .coffeeHalfFace ? w * 0.48 : w * 0.68
            p.addRoundedRect(in: CGRect(x: cupX, y: cupY, width: w * 0.11, height: h * 0.11), cornerSize: CGSize(width: 6, height: 6))

        case .beachSeated, .stairsLowAngle:
            p.addEllipse(in: CGRect(x: w * 0.40, y: h * 0.22, width: w * 0.17, height: h * 0.15))
            p.move(to: CGPoint(x: w * 0.44, y: h * 0.37))
            p.addLine(to: CGPoint(x: w * 0.28, y: h * 0.64))
            p.addLine(to: CGPoint(x: w * 0.48, y: h * 0.62))
            p.addLine(to: CGPoint(x: w * 0.36, y: h * 0.90))
            p.move(to: CGPoint(x: w * 0.55, y: h * 0.37))
            p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.66))
            p.addLine(to: CGPoint(x: w * 0.64, y: h * 0.92))

        case .coolStreet:
            p.addEllipse(in: CGRect(x: w * 0.48, y: h * 0.18, width: w * 0.17, height: h * 0.15))
            p.move(to: CGPoint(x: w * 0.53, y: h * 0.33))
            p.addQuadCurve(to: CGPoint(x: w * 0.30, y: h * 0.48), control: CGPoint(x: w * 0.38, y: h * 0.36))
            p.addLine(to: CGPoint(x: w * 0.34, y: h * 0.88))
            p.move(to: CGPoint(x: w * 0.61, y: h * 0.33))
            p.addQuadCurve(to: CGPoint(x: w * 0.80, y: h * 0.50), control: CGPoint(x: w * 0.74, y: h * 0.38))
            p.addLine(to: CGPoint(x: w * 0.74, y: h * 0.88))

        case .coupleClose:
            p.addEllipse(in: CGRect(x: w * 0.27, y: h * 0.22, width: w * 0.19, height: h * 0.17))
            p.addEllipse(in: CGRect(x: w * 0.51, y: h * 0.25, width: w * 0.18, height: h * 0.16))
            p.move(to: CGPoint(x: w * 0.31, y: h * 0.39))
            p.addQuadCurve(to: CGPoint(x: w * 0.14, y: h * 0.85), control: CGPoint(x: w * 0.15, y: h * 0.52))
            p.move(to: CGPoint(x: w * 0.65, y: h * 0.41))
            p.addQuadCurve(to: CGPoint(x: w * 0.85, y: h * 0.85), control: CGPoint(x: w * 0.84, y: h * 0.54))

        case .coupleFollowMe:
            p.addEllipse(in: CGRect(x: w * 0.42, y: h * 0.24, width: w * 0.16, height: h * 0.14))
            p.move(to: CGPoint(x: w * 0.44, y: h * 0.38))
            p.addLine(to: CGPoint(x: w * 0.36, y: h * 0.80))
            p.move(to: CGPoint(x: w * 0.56, y: h * 0.38))
            p.addLine(to: CGPoint(x: w * 0.64, y: h * 0.80))
            // Extended arm reaching toward camera bottom-right
            p.move(to: CGPoint(x: w * 0.57, y: h * 0.44))
            p.addQuadCurve(to: CGPoint(x: w * 0.76, y: h * 0.92), control: CGPoint(x: w * 0.75, y: h * 0.62))
        }

        return p
    }
}

// MARK: - Categorized 20-Pose AI Pose Coach Picker Sheet (120Hz Smooth)

struct AIPoseCoachSheetView: View {
    @ObservedObject var camera: CameraManager
    @Binding var activePose: PoseGuideItem?
    @Environment(\.dismiss) private var dismiss

    @State private var selectedCategory: PoseCategory = .all
    private let goldTint = Color(hex: "#FFD60A")

    private var filteredPoses: [PoseGuideItem] {
        if selectedCategory == .all { return PoseGuideItem.library }
        return PoseGuideItem.library.filter { $0.category == selectedCategory }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Fast 7-category filter bar
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 6) {
                        ForEach(PoseCategory.allCases) { cat in
                            let active = (selectedCategory == cat)
                            Button {
                                selectedCategory = cat
                                UISelectionFeedbackGenerator().selectionChanged()
                            } label: {
                                Text(cat.rawValue)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(active ? .black : .white.opacity(0.88))
                                    .padding(.horizontal, 11)
                                    .frame(height: 28)
                                    .fastGlassCard(active: active, tint: goldTint, cornerRadius: 999)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }
                .frame(height: 44)

                List {
                    if activePose != nil {
                        Section {
                            Button(role: .destructive) {
                                activePose = nil
                                dismiss()
                            } label: {
                                Label("Tắt khung dẫn dáng hiện tại", systemImage: "xmark.circle.fill")
                                    .font(.subheadline.bold())
                            }
                        }
                    }

                    Section("\(filteredPoses.count) dáng chụp — Chạm để bật khung dẫn dáng + góc máy") {
                        ForEach(filteredPoses) { item in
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
                                        Text("\(item.category.rawValue) • \(item.recommendedFocal.label)")
                                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                            .foregroundStyle(.black)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2.5)
                                            .background(selected ? goldTint : Color.white.opacity(0.85))
                                            .clipShape(Capsule())
                                    }
                                    Text("🧍 Dáng: \(item.tip)")
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.86))
                                    Text("📷 Góc máy: \(item.cameraAngleTip)")
                                        .font(.caption2)
                                        .foregroundStyle(goldTint.opacity(0.92))
                                }
                                .padding(.vertical, 3)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
            .navigationTitle("AI Gợi Ý Dáng (20 Kiểu)")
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
