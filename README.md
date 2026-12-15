# LuminaPro — Camera 3D LUT & Pro Manual cho iPhone 15 Pro

Ứng dụng chụp ảnh Native iOS (`SwiftUI + AVFoundation + CoreImage/Metal`) kết hợp **chụp ăn ngay với 3D LUT thời gian thực (60fps)** và **chế độ PRO chỉnh tay chuẩn máy ảnh** — thiết kế tối ưu cho **iPhone 15 Pro** (chip A17 Pro, cụm 3 camera 48MP + Apple ProRAW).

---

## Tính năng nổi bật

### 1. Chế độ chụp & quay ăn ngay (AUTO / Instant Mode)
- **15 bộ lọc 3D LUT (`.cube`) tích hợp sẵn:**
  - *Film & Cinema:* `Classic Chrome`, `Portra 400`, `GR Positive`, `Leica Mono`, `Cine 2383`, `Golden Hour`, `CineStill 800T`
  - *Nhập từ ZV-E10 LUT Studio:* `Tokyo Airy`, `Seoul Portrait`, `Đà Lạt Misty`, `Cafe Warm`, `Classic Neg`, `Fuji Eterna`, `Kodak Gold`, `Sony Clean Vlog`
- **Tự nhập file `.cube` của riêng bạn** (từ ứng dụng Tệp/Files trên iPhone, hỗ trợ cả LUT 17/33/65 từ Sony/Fuji/DaVinci).
- **Quay Video áp màu 3D LUT trực tiếp (HEVC + Audio):** Chuyển sang tab `VIDEO`, chọn LUT + Tone Pad + Film Optics rồi bấm quay — video xuất ra đã áp màu sẵn và lưu thẳng vào Thư viện Ảnh.
- **Đóng khung ảnh EXIF Leica & Polaroid (1 chạm):** Chọn `Leica W` (khung trắng chấm đỏ Leica), `Leica B` (khung đen), hoặc `Polaroid` — tự động in tiêu cự, khẩu độ, tốc độ màn trập, ISO, tên LUT và ngày chụp.
- **Chỉnh cường độ LUT (0–100%)** ngay trên khung ngắm trực tiếp.
- **Công thức màu (Recipes):** 6 công thức sẵn có (`Fuji Street`, `Portra Golden`, `Leica B&W`, `Night Cinema`, `Đà Lạt Sương`, `Seoul Chân Dung`) + lưu thêm công thức riêng của bạn.

### 2. Trải nghiệm kiểu iPhone đời mới (16/17/18 Pro Max)
- **Bảng Tone & Color Pad 2D:** Kéo 1 ngón tay để chỉnh trực tiếp độ sâu bóng (Moody/Bright), độ đậm màu (Mute/Rich) và độ ấm (Warmth).
- **Hiệu ứng quang học máy ảnh film:** `Film Grain` (hạt film), `Halation / Bloom` (loang sáng cổ điển), `Lens Vignette` (tối góc).
- **Chuyển nhanh 6 tiêu cự:** `13mm / 24mm / 28mm / 35mm / 48mm / 77mm` khai thác cụm 3 ống kính của iPhone 15 Pro.
- **Chụp 48MP HEIF + LUT** hoặc **Apple ProRAW + Ảnh LUT ăn ngay** (lưu đồng thời cả ảnh đã áp màu lẫn file RAW gốc).

### 3. Chế độ PRO chuẩn máy ảnh (Bật/tắt 1 chạm ở góc trên phải)
- Chỉnh tay **EV**, **ISO**, **Tốc độ màn trập (1/4000s – 0.5s)**, **Cân bằng trắng Kelvin (2500K – 8500K)**, **Lấy nét tay (Manual Focus)**.
- **Focus Peaking** (viền xanh lá báo vùng nét khi lấy nét tay).
- **Histogram trực tiếp** và **Thước cân bằng chân trời** (CoreMotion).
- Nhấn giữ khung ngắm để **Khóa nét & sáng (AE/AF Lock)**, chụm 2 ngón để zoom mượt.

---

## Hướng dẫn Build & Cài lên iPhone 15 Pro từ PC Windows (KHÔNG cần máy Mac)

### Bước 1: Đẩy thư mục dự án lên GitHub
1. Tạo 1 repository mới trên [github.com](https://github.com/new) (đặt tên `LuminaProCamera`, có thể để **Private** miễn phí).
2. Tải toàn bộ file trong thư mục `D:\AGENT LUONG\Projects\LuminaProCamera` lên repo (bằng **GitHub Desktop** cho Windows hoặc kéo thả trên web GitHub — nhớ giữ nguyên thư mục `.github/workflows/build-ipa.yml`).

### Bước 2: Để GitHub tự build file `.ipa` bằng máy Mac trên cloud (Miễn phí)
1. Vào tab **Actions** trên repo GitHub của bạn.
2. Chọn workflow **Build LuminaPro iOS IPA** (tự chạy khi đẩy code, hoặc bấm **Run workflow**).
3. Chờ khoảng 2–4 phút cho đến khi hiện dấu tích xanh.
4. Bấm vào lượt chạy đó, cuộn xuống mục **Artifacts** và tải về file **`LuminaPro-iOS-IPA`** → giải nén để lấy **`LuminaPro.ipa`**.

### Bước 3: Cài `LuminaPro.ipa` lên iPhone 15 Pro từ Windows
Chọn 1 trong 2 cách (không cần jailbreak):

- **Cách nhanh nhất — Sideloadly (trên Windows):**
  1. Cài **iTunes** (bản trực tiếp từ Apple, không phải Microsoft Store) và **Sideloadly** (`sideloadly.io`) trên Windows.
  2. Cắm iPhone 15 Pro vào PC bằng cáp USB-C, bấm **Tin cậy (Trust)** trên iPhone.
  3. Mở Sideloadly → kéo thả file `LuminaPro.ipa` vào → nhập Apple ID của bạn → bấm **Start**.
  4. Trên iPhone: vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** → bấm **Tin cậy** tài khoản của bạn.
  5. Bật **Chế độ nhà phát triển (Developer Mode)** nếu iOS yêu cầu (*Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển*).
- **Cách tiện lâu dài — SideStore:** Cài SideStore 1 lần từ Windows, sau đó cài `LuminaPro.ipa` ngay trên iPhone và tự gia hạn qua Wi-Fi không cần cắm lại PC mỗi 7 ngày.
