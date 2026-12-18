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
    case carBike = "Ô tô & Xe"
    case aoDai = "Áo dài & Thơ"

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
        ),

        // MARK: Toàn thân mở rộng (+4)
        PoseGuideItem(
            id: "pose_crosswalk_stride",
            title: "Sải bước qua vạch sang đường",
            category: .fullBody,
            tip: "Sải bước dài tự tin trên vạch trắng sang đường, đánh tay nhẹ, đầu hơi ngoảnh sang bên.",
            cameraAngleTip: "Ngồi thấp 28mm–35mm chụp chếch ngang phố để lấy trọn chiều sâu vạch kẻ đường.",
            recommendedFocal: .mm35,
            recommendedLUTID: "shibuya_street_cool",
            silhouette: .walkingCandid
        ),
        PoseGuideItem(
            id: "pose_mirror_ootd",
            title: "Chụp OOTD trước gương / cửa kính",
            category: .fullBody,
            tip: "Đứng nghiêng 30°, 1 chân bước lên trước, điện thoại che nhẹ 1/3 dưới khuôn mặt.",
            cameraAngleTip: "Dùng 24mm giữ đường thẳng khung gương song song 2 mép màn hình.",
            recommendedFocal: .mm24,
            recommendedLUTID: "ootd_crisp_neutral",
            silhouette: .standingFull
        ),
        PoseGuideItem(
            id: "pose_wall_leg_up",
            title: "Tựa lưng tường co 1 chân phong cách",
            category: .fullBody,
            tip: "Dựa nhẹ lưng vào tường gạch/bê tông, co 1 bàn chân tựa lên tường, 2 tay buông tự nhiên.",
            cameraAngleTip: "Chụp 35mm từ góc thấp hơn ngực để kéo dài tỷ lệ đôi chân.",
            recommendedFocal: .mm35,
            recommendedLUTID: "nyc_concrete_35",
            silhouette: .coolStreet
        ),
        PoseGuideItem(
            id: "pose_staircase_dress",
            title: "Xoay nhẹ chân váy trên cầu thang",
            category: .fullBody,
            tip: "Bước lên 2 bậc thang rồi xoay nhẹ người, tay giữ tà váy tạo độ bay bồng bềnh.",
            cameraAngleTip: "Đặt máy dưới chân cầu thang hướng lên góc 24mm–28mm.",
            recommendedFocal: .mm28,
            recommendedLUTID: "seoul_milk_tea",
            silhouette: .stairsLowAngle
        ),

        // MARK: Chân dung mở rộng (+4)
        PoseGuideItem(
            id: "pose_douyin_hair_tuck",
            title: "Vén tóc qua tai kiểu Douyin",
            category: .portrait,
            tip: "Một tay nhẹ nhàng vén lọn tóc mai ra sau tai, mắt nhìn mơ màng vào camera, nghiêng đầu 10°.",
            cameraAngleTip: "Bật CHÂN DUNG 77mm f/1.8, dùng màu 'Douyin Glass Skin' cho da sáng trong.",
            recommendedFocal: .mm77,
            recommendedLUTID: "douyin_glass_skin",
            silhouette: .handOnChin
        ),
        PoseGuideItem(
            id: "pose_flower_frame",
            title: "Cầm bó hoa / nhánh hoa che góc mặt",
            category: .portrait,
            tip: "Đưa bó hoa hoặc 1 cành hoa gần má, mắt nhìn xuyên qua tán lá hoặc mỉm cười nhẹ.",
            cameraAngleTip: "Đặt 1 bông hoa mờ ngay sát ống kính làm tiền cảnh bokeh, chụp 48mm–77mm.",
            recommendedFocal: .mm77,
            recommendedLUTID: "sakura_spring_skin",
            silhouette: .coffeeHalfFace
        ),
        PoseGuideItem(
            id: "pose_sunglasses_drop",
            title: "Kéo nhẹ kính râm nhìn qua gọng",
            category: .portrait,
            tip: "Dùng 1 ngón tay đẩy nhẹ gọng kính râm xuống sống mũi, ánh mắt sắc nhìn thẳng ống kính.",
            cameraAngleTip: "Chụp bán thân 48mm ngoài trời nắng, dùng màu 'iPhone 18 Rose Gold' hoặc 'Leica SL3'.",
            recommendedFocal: .mm48,
            recommendedLUTID: "iphone18_rose_gold",
            silhouette: .halfBodyTurn
        ),
        PoseGuideItem(
            id: "pose_window_shadow",
            title: "Ánh nắng rọi qua rèm cửa (Cinematic)",
            category: .portrait,
            tip: "Đứng nghiêng gần cửa sổ để vệt nắng chiếu chéo qua mắt và sống mũi, mắt nhắm hờ hoặc nhìn xa.",
            cameraAngleTip: "Vuốt giảm -0.4 EV để nền tối sâu, nổi bật hoàn toàn vệt nắng trên khuôn mặt.",
            recommendedFocal: .mm48,
            recommendedLUTID: "cantonese_film_girl",
            silhouette: .halfBodyTurn
        ),

        // MARK: Quán Cafe mở rộng (+3)
        PoseGuideItem(
            id: "pose_cafe_overhead_table",
            title: "Tạo dáng cạnh bàn bánh & trà",
            category: .cafe,
            tip: "Ngồi xoay chéo thân 45°, một tay cầm thìa/nĩa nhỏ gần đĩa bánh, cười nhẹ hướng camera.",
            cameraAngleTip: "Chụp góc hơi cao từ trên xuống 30° với tiêu cự 35mm để thấy trọn bàn đẹp.",
            recommendedFocal: .mm35,
            recommendedLUTID: "minimalist_white_cafe",
            silhouette: .cafeSeated
        ),
        PoseGuideItem(
            id: "pose_cafe_outdoor_chair",
            title: "Ngồi ghế vỉa hè bắt chéo chân chill",
            category: .cafe,
            tip: "Ngả lưng thoải mái vào ghế cafe ngoài trời, bắt chéo chân hướng về camera để chân trông dài hơn.",
            cameraAngleTip: "Dùng 28mm–35mm ngang tầm bàn, chọn 'Matcha & Wood' hoặc 'Sài Gòn Cafe Sáng'.",
            recommendedFocal: .mm35,
            recommendedLUTID: "matcha_wood_warmth",
            silhouette: .stairsLowAngle
        ),
        PoseGuideItem(
            id: "pose_cafe_cheers_pov",
            title: "Cụng ly góc nhìn người yêu (POV)",
            category: .cafe,
            tip: "Người đối diện giơ ly nước hướng về camera như đang cụng ly hẹn hò, cười tít mắt cực tình.",
            cameraAngleTip: "Chụp 24mm–28mm, chạm lấy nét vào khuôn mặt để ly nước phía trước mờ ảo tự nhiên.",
            recommendedFocal: .mm28,
            recommendedLUTID: "seoul_bakery_cream",
            silhouette: .coffeeHalfFace
        ),

        // MARK: Nắng & Biển mở rộng (+2)
        PoseGuideItem(
            id: "pose_beach_hat_back",
            title: "Đội nón cói quay lưng nhìn ra biển",
            category: .sunBeach,
            tip: "Một tay giữ nhẹ vành mũ cói tránh gió bay, quay lưng hướng biển xanh rồi nghiêng nhẹ góc mặt.",
            cameraAngleTip: "Chụp 35mm lấy 2/3 trời và biển, dùng 'Côn Đảo Xanh Ngọc' hoặc 'Maldives Aqua'.",
            recommendedFocal: .mm35,
            recommendedLUTID: "condao_emerald_bay",
            silhouette: .lookBackOverShoulder
        ),
        PoseGuideItem(
            id: "pose_sunset_silhouette",
            title: "Chụp ngược sáng bóng đen hoàng hôn",
            category: .sunBeach,
            tip: "Đứng nghiêng để lộ đường nét khuôn mặt & dáng người rõ ràng trước mặt trời đang lặn.",
            cameraAngleTip: "Vuốt giảm -1.2 EV để bầu trời rực cam đỏ và bóng người đen sắc nét đầy nghệ thuật.",
            recommendedFocal: .mm48,
            recommendedLUTID: "vungtau_golden_coast",
            silhouette: .beachOpenArms
        ),

        // MARK: Nam tính mở rộng (+2)
        PoseGuideItem(
            id: "pose_men_jacket_shoulder",
            title: "Vắt áo khoác lên vai bước đi",
            category: .men,
            tip: "Dùng 1 tay vắt áo khoác nhẹ qua vai, tay kia đút túi quần, bước chậm nhìn thẳng đầy tự tin.",
            cameraAngleTip: "Dùng 35mm–48mm, bật 'Urban Olive' hoặc 'Leica SL3 Classic' siêu nam tính.",
            recommendedFocal: .mm48,
            recommendedLUTID: "urban_olive_grit",
            silhouette: .walkingCandid
        ),
        PoseGuideItem(
            id: "pose_men_night_neon",
            title: "Chân dung đêm phố đèn Neon",
            category: .men,
            tip: "Đứng gần biển hiệu sáng đèn để ánh đèn chiếu ven 1 bên mặt, tựa lan can nhìn xa xăm.",
            cameraAngleTip: "Bật CHÂN DUNG 48mm f/1.8 để đèn phố phía sau hóa thành bokeh tròn lung linh.",
            recommendedFocal: .mm48,
            recommendedLUTID: "tokyo_midnight_cyan",
            silhouette: .balconyLean
        ),

        // MARK: Ô tô & Xe (+3)
        PoseGuideItem(
            id: "pose_car_lean_door",
            title: "Tựa cửa / nắp capo xe sang trọng",
            category: .carBike,
            tip: "Tựa nhẹ hông vào cánh cửa hoặc đầu xe, khoanh tay hoặc 1 tay chạm kính râm, chân bắt chéo.",
            cameraAngleTip: "Chụp góc 3/4 đầu xe với 28mm–35mm để thấy trọn dáng xe và người cực ngầu.",
            recommendedFocal: .mm35,
            recommendedLUTID: "leica_sl3_classic",
            silhouette: .coolStreet
        ),
        PoseGuideItem(
            id: "pose_car_inside_window",
            title: "Ngồi trong xe nhìn ra cửa kính",
            category: .carBike,
            tip: "Hạ kính xe xuống, tựa khuỷu tay lên thành cửa, nghiêng mặt hứng nắng chiều chiếu vào xe.",
            cameraAngleTip: "Đứng ngoài chụp qua khung cửa kính ở 48mm f/2.0 tạo khung tự nhiên siêu điện ảnh.",
            recommendedFocal: .mm48,
            recommendedLUTID: "warm_apricot_glow",
            silhouette: .cafeSeated
        ),
        PoseGuideItem(
            id: "pose_motorbike_trip",
            title: "Phượt xe máy / Vespa giữa phố núi",
            category: .carBike,
            tip: "Ngồi thẳng lưng trên yên xe, 1 chân chống đất duỗi thẳng, tay đặt nhẹ lên ghi-đông quay mặt cười.",
            cameraAngleTip: "Dùng 24mm–28mm lấy cả cung đường và mây núi phía sau (Đà Lạt / Tây Bắc).",
            recommendedFocal: .mm28,
            recommendedLUTID: "taybac_cloud_hunt",
            silhouette: .stairsLowAngle
        ),

        // MARK: Áo dài & Thơ (+2)
        PoseGuideItem(
            id: "pose_aodai_lotus",
            title: "Áo dài nghiêng nón lá dịu dàng",
            category: .aoDai,
            tip: "Đứng xoay thân 45° tôn đường cong tà áo dài, tay cầm nhẹ vành nón lá đặt ngang hông hoặc vai.",
            cameraAngleTip: "Chụp 48mm–77mm f/2.0, dùng 'Huế Cố Đô Trầm' hoặc 'Kyoto Porcelain' cực mềm mại.",
            recommendedFocal: .mm48,
            recommendedLUTID: "hue_imperial_calm",
            silhouette: .standingFull
        ),
        PoseGuideItem(
            id: "pose_aodai_walk_temple",
            title: "Thướt tha bước đi giữa phố cổ",
            category: .aoDai,
            tip: "Bước chậm nhẹ nhàng, 1 tay nâng khẽ vạt tà áo dài trước, đầu hơi cúi e ấp rồi mỉm cười.",
            cameraAngleTip: "Đặt chủ thể ở vạch 1/3 khung hình 35mm, lấy tường vàng phố cổ làm hậu cảnh.",
            recommendedFocal: .mm35,
            recommendedLUTID: "champagne_backlit",
            silhouette: .walkingCandid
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
