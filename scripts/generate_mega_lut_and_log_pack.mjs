import fs from "fs";
import path from "path";
import { createRequire } from "module";

const require = createRequire(import.meta.url);
global.window = {};
require("D:/AGENT LUONG/Projects/zve10-lut-studio/static/luts.js");

const engine = global.window.LUTEngine;
const rootDir = "D:/AGENT LUONG/Projects/LuminaProCamera";
const outDir = path.join(rootDir, "Resources", "LUTs");
const swiftCatalogPath = path.join(rootDir, "Sources", "Engine", "BuiltInLUTCatalog.swift");

// Clean old .cube files so we have a crisp, deduplicated library
if (fs.existsSync(outDir)) {
  for (const f of fs.readdirSync(outDir)) {
    if (f.endsWith(".cube")) fs.unlinkSync(path.join(outDir, f));
  }
} else {
  fs.mkdirSync(outDir, { recursive: true });
}

const clamp = (v, lo = 0, hi = 1) => (v < lo ? lo : v > hi ? hi : v);

function srgbToLinear(c) {
  c = clamp(c);
  return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

function linearToSrgb(c) {
  c = clamp(c);
  return c <= 0.0031308 ? c * 12.92 : 1.055 * Math.pow(c, 1 / 2.4) - 0.055;
}

function filmicShoulder(x) {
  x = Math.max(0, x);
  const a = 2.51, b = 0.03, c = 2.43, d = 0.59, e = 0.14;
  return clamp((x * (a * x + b)) / (x * (c * x + d) + e));
}

function desaturateLinear(r, g, b, sat) {
  const y = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  return [
    clamp(y + (r - y) * sat, 0, 2),
    clamp(y + (g - y) * sat, 0, 2),
    clamp(y + (b - y) * sat, 0, 2),
  ];
}

// ============================================================================
// 1. Official Mathematical Cinema Log OETF Curves (Encode & Decode)
// ============================================================================

const LOG_SPECS = [
  {
    key: "appleLog",
    encodeFile: "Encode_AppleLog.cube",
    delogFile: "DeLog_AppleLog.cube",
    delogId: "delog_apple_log",
    delogName: "Apple Log → 709",
    delogSub: "Chuẩn Apple Log iPhone",
    delogDesc: "Chuyển video/ảnh quay bằng Apple Log trên iPhone 15/16/17 Pro về màu chuẩn Rec.709 tự nhiên.",
    accent: "#38B000",
    satEncode: 0.72,
    encode1D: (L) => {
      // Official Apple Log White Paper OETF
      const R0 = -0.05641088, Rt = 0.01, c = 47.28711236, b = 0.00964052, gamma = 0.08550479, d = 0.69336945;
      const R = clamp(L * 0.9, R0, 1.0);
      if (R < Rt) return clamp(c * Math.pow(R - R0, 2));
      return clamp(gamma * Math.log2(R + b) + d);
    },
    decode1D: (P) => {
      const R0 = -0.05641088, Rt = 0.01, c = 47.28711236, b = 0.00964052, gamma = 0.08550479, d = 0.69336945;
      const Pt = c * Math.pow(Rt - R0, 2);
      let R = P < Pt ? Math.sqrt(Math.max(0, P / c)) + R0 : Math.pow(2.0, (P - d) / gamma) - b;
      return filmicShoulder(Math.max(0, R) * 1.25);
    },
  },
  {
    key: "sonySLog3",
    encodeFile: "Encode_SonySLog3.cube",
    delogFile: "DeLog_SonySLog3.cube",
    delogId: "delog_sony_slog3",
    delogName: "S-Log3 → 709",
    delogSub: "Sony FX3 / A7S3 / ZV-E10",
    delogDesc: "Chuyển màu Sony S-Log3 (S-Gamut3.Cine) về chuẩn điện ảnh Rec.709 sắc nét, giàu chi tiết.",
    accent: "#FF9F1C",
    satEncode: 0.68,
    encode1D: (L) => {
      const x = L * 0.9;
      if (x >= 0.01125) {
        return clamp((420.0 + Math.log10((x + 0.01) / 0.19) * 261.5) / 1023.0);
      }
      return clamp(((x * (171.2102946929 - 95.0)) / 0.01125 + 95.0) / 1023.0);
    },
    decode1D: (v) => {
      let L;
      if (v >= 171.2102946929 / 1023.0) {
        L = Math.pow(10.0, (v * 1023.0 - 420.0) / 261.5) * 0.19 - 0.01;
      } else {
        L = ((v * 1023.0 - 95.0) * 0.01125) / (171.2102946929 - 95.0);
      }
      return filmicShoulder(Math.max(0, L) * 1.32);
    },
  },
  {
    key: "sonySLog2",
    encodeFile: "Encode_SonySLog2.cube",
    delogFile: "DeLog_SonySLog2.cube",
    delogId: "delog_sony_slog2",
    delogName: "S-Log2 → 709",
    delogSub: "Sony Alpha S-Log2",
    delogDesc: "Chuyển màu Sony S-Log2 về tương phản chuẩn, giữ highlight bầu trời cực tốt.",
    accent: "#F77F00",
    satEncode: 0.74,
    encode1D: (L) => {
      const x = Math.max(0, L * 0.9);
      const y = 0.432699 * Math.log10(x / 0.9 + 0.037584) + 0.616596 + 0.03;
      return clamp(0.0300012 + 0.9699988 * clamp(y));
    },
    decode1D: (v) => {
      const scaled = (v - 0.0300012) / 0.9699988;
      if (scaled <= 0) return 0;
      const L = (Math.pow(10.0, (scaled - 0.646596) / 0.432699) - 0.037584) * 0.9;
      return filmicShoulder(Math.max(0, L) * 1.25);
    },
  },
  {
    key: "arriLogC4",
    encodeFile: "Encode_ARRILogC4.cube",
    delogFile: "DeLog_ARRILogC4.cube",
    delogId: "delog_arri_logc4",
    delogName: "ARRI LogC4 → 709",
    delogSub: "Hollywood Alexa 35",
    delogDesc: "Đường cong điện ảnh ARRI LogC4 trứ danh: vùng sáng chuyển siêu mượt, màu da chuẩn phim rạp.",
    accent: "#2EC4B6",
    satEncode: 0.66,
    encode1D: (L) => {
      // ARRI LogC4 transfer approximation mapped for SDR sensor range
      const a = 2231.8263, b = 0.90713587, c = 0.092864125, s = -0.0004397;
      const x = Math.max(s, L * 0.85);
      return clamp((Math.log2(a * x + 64.0) - 6.0) / 14.0 * b + c);
    },
    decode1D: (v) => {
      const a = 2231.8263, b = 0.90713587, c = 0.092864125;
      const L = (Math.pow(2.0, ((v - c) / b) * 14.0 + 6.0) - 64.0) / a;
      return filmicShoulder(Math.max(0, L) * 1.38);
    },
  },
  {
    key: "canonCLog3",
    encodeFile: "Encode_CanonCLog3.cube",
    delogFile: "DeLog_CanonCLog3.cube",
    delogId: "delog_canon_clog3",
    delogName: "Canon C-Log3 → 709",
    delogSub: "Canon Cinema EOS",
    delogDesc: "Chuyển Canon C-Log3 về màu chuẩn với tông da hồng hào ấm áp đặc trưng Canon.",
    accent: "#E63946",
    satEncode: 0.73,
    encode1D: (L) => {
      const x = L * 0.9;
      if (x < 0.014) return clamp(0.0730597 + 1.9754798 * x);
      return clamp(0.36726845 * Math.log10(x * 14.98325 + 1.0) + 0.12783901);
    },
    decode1D: (v) => {
      let L;
      if (v < 0.1007) L = (v - 0.0730597) / 1.9754798;
      else L = (Math.pow(10.0, (v - 0.12783901) / 0.36726845) - 1.0) / 14.98325;
      return filmicShoulder(Math.max(0, L) * 1.28);
    },
  },
  {
    key: "fujiFLog2",
    encodeFile: "Encode_FujiFLog2.cube",
    delogFile: "DeLog_FujiFLog2.cube",
    delogId: "delog_fuji_flog2",
    delogName: "Fuji F-Log2 → 709",
    delogSub: "Fujifilm X-H2S / GFX",
    delogDesc: "Chuyển Fujifilm F-Log2 về màu phim tự nhiên, giữ chi tiết mây trời và bóng râm cực rộng.",
    accent: "#06D6A0",
    satEncode: 0.70,
    encode1D: (L) => {
      const a = 5.555556, b = 0.064829, c = 0.245281, d = 0.384316, cut = 0.000889;
      const x = Math.max(0, L * 0.9);
      if (x < cut) return clamp(8.799461 * x + 0.092864);
      return clamp(c * Math.log10(a * x + b) + d);
    },
    decode1D: (v) => {
      const a = 5.555556, b = 0.064829, c = 0.245281, d = 0.384316;
      let L = v < 0.100686 ? (v - 0.092864) / 8.799461 : (Math.pow(10.0, (v - d) / c) - b) / a;
      return filmicShoulder(Math.max(0, L) * 1.28);
    },
  },
  {
    key: "djiDLogM",
    encodeFile: "Encode_DJIDLogM.cube",
    delogFile: "DeLog_DJIDLogM.cube",
    delogId: "delog_dji_dlogm",
    delogName: "DJI D-Log M → 709",
    delogSub: "Dễ chỉnh CapCut / DJI",
    delogDesc: "D-Log M phẳng vừa phải kiểu DJI Pocket 3 / Action 5 — kéo nhẹ trên CapCut điện thoại đẹp liền.",
    accent: "#4EA8DE",
    satEncode: 0.80,
    encode1D: (L) => {
      // Semi-flat D-Log M curve (higher midtone contrast for fast mobile grading)
      const x = clamp(L);
      return clamp(0.065 + 0.875 * (0.32 * Math.log10(9.5 * x + 1.0) + 0.68 * Math.pow(x, 0.45)) / 1.01);
    },
    decode1D: (v) => {
      const t = clamp((v - 0.065) / 0.875);
      const L = Math.pow(t, 2.05);
      return filmicShoulder(L * 1.25);
    },
  },
  {
    key: "redLog3G10",
    encodeFile: "Encode_REDLog3G10.cube",
    delogFile: "DeLog_REDLog3G10.cube",
    delogId: "delog_red_log3g10",
    delogName: "RED Log3G10 → 709",
    delogSub: "RED V-Raptor Cinema",
    delogDesc: "Chuẩn REDWideGamutRGB / Log3G10: tương phản điện ảnh uy lực, giữ vùng sáng mạnh không cháy.",
    accent: "#FF4D6D",
    satEncode: 0.68,
    encode1D: (L) => {
      const a = 0.224282, b = 155.975327, c = 0.01;
      const x = Math.max(-c, L * 0.9);
      return clamp(a * Math.log10((x + c) * b + 1.0));
    },
    decode1D: (v) => {
      const a = 0.224282, b = 155.975327, c = 0.01;
      const L = (Math.pow(10.0, v / a) - 1.0) / b - c;
      return filmicShoulder(Math.max(0, L) * 1.32);
    },
  },
];

function writeCubeFile(filePath, title, size, fn) {
  const lines = [
    `TITLE "${title.replace(/"/g, "'")}"`,
    `DOMAIN_MIN 0.0 0.0 0.0`,
    `DOMAIN_MAX 1.0 1.0 1.0`,
    `LUT_3D_SIZE ${size}`,
  ];
  const inv = 1 / (size - 1);
  for (let b = 0; b < size; b++) {
    for (let g = 0; g < size; g++) {
      for (let r = 0; r < size; r++) {
        const [ro, go, bo] = fn(r * inv, g * inv, b * inv);
        lines.push(`${clamp(ro).toFixed(4)} ${clamp(go).toFixed(4)} ${clamp(bo).toFixed(4)}`);
      }
    }
  }
  fs.writeFileSync(filePath, lines.join("\n") + "\n", "utf8");
}

for (const spec of LOG_SPECS) {
  // 1) Log Encoder LUT (sRGB camera buffer -> Flat Cinema Log)
  writeCubeFile(path.join(outDir, spec.encodeFile), `Encode ${spec.key}`, 25, (r, g, b) => {
    let lr = srgbToLinear(r), lg = srgbToLinear(g), lb = srgbToLinear(b);
    [lr, lg, lb] = desaturateLinear(lr, lg, lb, spec.satEncode);
    return [spec.encode1D(lr), spec.encode1D(lg), spec.encode1D(lb)];
  });

  // 2) De-Log -> Rec.709 LUT (Flat Cinema Log -> Filmic Rec.709 sRGB)
  writeCubeFile(path.join(outDir, spec.delogFile), spec.delogName, 25, (r, g, b) => {
    let lr = spec.decode1D(r), lg = spec.decode1D(g), lb = spec.decode1D(b);
    [lr, lg, lb] = desaturateLinear(lr, lg, lb, 1.0 / spec.satEncode);
    return [linearToSrgb(lr), linearToSrgb(lg), linearToSrgb(lb)];
  });
}
console.log(`Generated ${LOG_SPECS.length} Log Encoders + ${LOG_SPECS.length} De-Log LUTs`);

// ============================================================================
// 2. Categorize ALL 140 Creative LUTs from zve10-lut-studio into 11 Genres
// ============================================================================

function classifyLUT(item) {
  const id = item.id.toLowerCase();
  const name = item.name.toLowerCase();
  const cat = (item.category || "").toLowerCase();

  // 1. B&W (Đen trắng)
  if (
    id.includes("-bw") || id.includes("monochrom") || id.includes("acros") ||
    id.includes("trix") || id.includes("hp5") || id.includes("noir") ||
    name.includes("trắng đen") || name.includes("b&w")
  ) {
    return { genre: ".bw", badge: "Đen trắng", hex: "#BDBDBD" };
  }

  // 2. Vietnam & Travel Locales (Việt Nam)
  if (
    /dalat|hanoi|saigon|hoian|danang|hagiang|nhatrang|phuquoc|sapa/.test(id)
  ) {
    return { genre: ".vietnam", badge: "Việt Nam", hex: "#2EC4B6" };
  }

  // 3. Night & Neon (Chụp đêm)
  if (
    /800t|500t|night|neon|cyberpunk|blade-runner|woelfel|hongkong|lowlight|seoul-night/.test(id)
  ) {
    return { genre: ".night", badge: "Chụp đêm", hex: "#9D4EDD" };
  }

  // 4. Wedding & Cafe / Food (Cưới & Cafe)
  if (
    cat === "wedding" ||
    /wedding|bride|elopement|cafe|coffee|food|matcha-latte|pro-400h|paris-cafe/.test(id)
  ) {
    return { genre: ".cafeWedding", badge: "Cưới & Cafe", hex: "#E5989B" };
  }

  // 5. Portrait & Skin (Chân dung)
  if (
    cat === "portrait" ||
    /portrait|skin|astia|portra-160|portra-400|portra-800|jeju|milky|xiaohongshu|pro-neg|canon-warm|canon-eos|hasselblad-x2d/.test(id)
  ) {
    return { genre: ".portrait", badge: "Chân dung", hex: "#FFB5A7" };
  }

  // 6. Camera Brands (Máy ảnh hãng: Leica, Fuji Reala/Nostalgic, Hasselblad, Ricoh, Nikon, Sony, DJI, Apple)
  if (
    /leica-|hasselblad-natural|ricoh-gr|nikon-z|sony-clean|sony-product|sony-skin|sony-scinetone|dji-pocket|apple-style|fuji-reala|fuji-nostalgic/.test(id)
  ) {
    return { genre: ".cameraBrand", badge: "Hệ máy ảnh", hex: "#E63946" };
  }

  // 7. Sky, Sea & Nature Landscape (Trời & Biển)
  if (
    /tokyo-airy|okinawa|pastel-summer|velvia|vivid-travel|kyoto-matcha|kyoto-rainy|bali|swiss-alps|alpine|autumn-maple|national-geographic|sam-kolder|teal-gold/.test(id)
  ) {
    return { genre: ".sky", badge: "Trời & Biển", hex: "#4CC9F0" };
  }

  // 8. Cinema Hollywood (Điện ảnh)
  if (
    cat === "cinematic" ||
    /2383|250d|eterna|bleach-bypass|xpan|anamorphic|wong-kar-wai|wes-anderson|dune|a24|nordic|london-foggy/.test(id)
  ) {
    return { genre: ".cinema", badge: "Điện ảnh", hex: "#3AA8C1" };
  }

  // 9. Vintage Film & Y2K Digicam (Film & Y2K)
  if (
    cat === "film" ||
    /kodak|fuji|agfa|lomo|contax|mamiya|polaroid|ccd-digicam|flash-90s|y2k|threads-clean|400d/.test(id)
  ) {
    return { genre: ".film", badge: "Film & Y2K", hex: "#F4A261" };
  }

  // 10. Street & Editorial Magazine (Đường phố)
  return { genre: ".street", badge: "Đường phố", hex: "#8ECAE6" };
}

function shortVietnameseSub(desc) {
  if (!desc) return "Màu chụp ăn ngay";
  // Extract a concise ~22-char summary from the rich Vietnamese description
  const firstClause = desc.split(/[:.,—–-]/)[0].trim();
  return firstClause.length <= 24 ? firstClause : firstClause.slice(0, 23).trim() + "…";
}

const swiftEntries = [];
const countsByGenre = {};

for (const item of engine.BUILTIN_LUTS) {
  const safeId = item.id.replace(/[^a-zA-Z0-9_]/g, "_");
  const fileName = `NDL_${safeId}.cube`;
  const lut = engine.getBuiltinLUT(item.id);
  const size = lut.size;
  const data = lut.data;

  const lines = [
    `TITLE "${item.name.replace(/"/g, "'")}"`,
    `DOMAIN_MIN 0.0 0.0 0.0`,
    `DOMAIN_MAX 1.0 1.0 1.0`,
    `LUT_3D_SIZE ${size}`,
  ];
  for (let b = 0; b < size; b++) {
    for (let g = 0; g < size; g++) {
      for (let r = 0; r < size; r++) {
        const x = b * size + r;
        const y = g;
        const idx = (y * size * size + x) * 4;
        lines.push(`${(data[idx] / 255).toFixed(4)} ${(data[idx + 1] / 255).toFixed(4)} ${(data[idx + 2] / 255).toFixed(4)}`);
      }
    }
  }
  fs.writeFileSync(path.join(outDir, fileName), lines.join("\n") + "\n", "utf8");

  const cls = classifyLUT(item);
  countsByGenre[cls.genre] = (countsByGenre[cls.genre] || 0) + 1;

  const cleanName = item.name.replace(/ZV-E10\s*/g, "").replace(/"/g, "'");
  const cleanSub = shortVietnameseSub(item.desc).replace(/"/g, "'");
  const cleanDesc = (item.desc || "").replace(/Sony ZV-E10/g, "iPhone 15 Pro").replace(/ZV-E10/g, "iPhone 15 Pro").replace(/"/g, "'");

  swiftEntries.push(`        LUTPreset(
            id: "${safeId}",
            name: "${cleanName}",
            subtitle: "${cleanSub}",
            detailHint: "${cleanDesc}",
            category: "${cls.badge}",
            genre: ${cls.genre},
            fileName: "${fileName}",
            isBuiltIn: true,
            accentHex: "${cls.hex}"
        )`);
}

// Append the 8 Technical De-Log -> Rec.709 LUTs into `.delog` genre!
for (const spec of LOG_SPECS) {
  countsByGenre[".delog"] = (countsByGenre[".delog"] || 0) + 1;
  swiftEntries.push(`        LUTPreset(
            id: "${spec.delogId}",
            name: "${spec.delogName}",
            subtitle: "${spec.delogSub}",
            detailHint: "${spec.delogDesc}",
            category: "De-Log",
            genre: .delog,
            fileName: "${spec.delogFile}",
            isBuiltIn: true,
            accentHex: "${spec.accent}"
        )`);
}

const swiftSource = `import Foundation

// Auto-generated NDLPro Cam Mega 3D LUT Catalog (${swiftEntries.length} Built-in Presets)
// © 2026 NDLPro Cam — Bản quyền thuộc về Nguyễn Đức Lương

enum BuiltInLUTCatalog {
    static let all: [LUTPreset] = [
        .none,
${swiftEntries.join(",\n")}
    ]
}
`;

fs.writeFileSync(swiftCatalogPath, swiftSource, "utf8");
console.log(`Total creative + De-Log presets generated: ${swiftEntries.length}`);
console.log("Genre breakdown:", countsByGenre);
