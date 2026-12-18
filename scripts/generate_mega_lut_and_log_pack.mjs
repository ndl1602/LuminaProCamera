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

// ============================================================================
// 2B. 62 Signature NDLPro Cam v3.6 Exclusive 3D LUTs (Bringing Total to 210!)
// ============================================================================

function rgbToHsl(r, g, b) {
  const max = Math.max(r, g, b), min = Math.min(r, g, b);
  let h = 0, s = 0;
  const l = (max + min) / 2;
  if (max !== min) {
    const d = max - min;
    s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    if (max === r) h = ((g - b) / d + (g < b ? 6 : 0)) / 6;
    else if (max === g) h = ((b - r) / d + 2) / 6;
    else h = ((r - g) / d + 4) / 6;
  }
  return [h, s, l];
}

function hslToRgb(h, s, l) {
  h = ((h % 1) + 1) % 1;
  if (s === 0) return [l, l, l];
  const q = l < 0.5 ? l * (1 + s) : l + s - l * s;
  const p = 2 * l - q;
  const hue2rgb = (t) => {
    if (t < 0) t += 1;
    if (t > 1) t -= 1;
    if (t < 1 / 6) return p + (q - p) * 6 * t;
    if (t < 1 / 2) return q;
    if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
    return p;
  };
  return [hue2rgb(h + 1 / 3), hue2rgb(h), hue2rgb(h - 1 / 3)];
}

function applyParametricGrade(r, g, b, p) {
  // 1. Exposure & Contrast S-curve
  const exp = Math.pow(2, p.exp || 0);
  let ro = clamp(r * exp), go = clamp(g * exp), bo = clamp(b * exp);
  const contrast = p.contrast || 1.0;
  const curve = (v) => {
    const centered = (v - 0.5) * contrast + 0.5;
    const lifted = (p.fade || 0) + (1 - (p.fade || 0)) * clamp(centered);
    return clamp(lifted);
  };
  ro = curve(ro); go = curve(go); bo = curve(bo);

  // 2. Temperature & Tint
  const temp = p.temp || 0;
  const tint = p.tint || 0;
  ro = clamp(ro + temp * 0.12 + tint * 0.04);
  go = clamp(go - tint * 0.07);
  bo = clamp(bo - temp * 0.12 + tint * 0.04);

  // 3. Shadow / Highlight Split Toning
  const lum = 0.2126 * ro + 0.7152 * go + 0.0722 * bo;
  const shW = Math.pow(1 - lum, 2.0);
  const hiW = Math.pow(lum, 2.0);
  if (p.sh) {
    ro = clamp(ro + p.sh[0] * shW * 0.16);
    go = clamp(go + p.sh[1] * shW * 0.16);
    bo = clamp(bo + p.sh[2] * shW * 0.16);
  }
  if (p.hi) {
    ro = clamp(ro + p.hi[0] * hiW * 0.16);
    go = clamp(go + p.hi[1] * hiW * 0.16);
    bo = clamp(bo + p.hi[2] * hiW * 0.16);
  }

  // 4. HSL Saturation / Selective Hue Shift / B&W
  if (p.bw) {
    const bwMix = p.bwMix || [0.30, 0.58, 0.12];
    let y = clamp(ro * bwMix[0] + go * bwMix[1] + bo * bwMix[2]);
    y = clamp((y - 0.5) * (p.bwCon || 1.15) + 0.5 + (p.fade || 0) * 0.5);
    const tone = p.bwTone || [0, 0, 0];
    return [clamp(y + tone[0]), clamp(y + tone[1]), clamp(y + tone[2])];
  }

  let [h, s, l] = rgbToHsl(ro, go, bo);
  s = clamp(s * (p.sat ?? 1.0));

  // Protect & flatter warm skin tones (hue 0.02..0.11) when requested
  if (p.skinSoft && h >= 0.01 && h <= 0.12) {
    s = clamp(s * 0.88);
    l = clamp(l + (p.skinBright || 0.035));
    h = h + (p.skinPink ? -0.012 : 0.0);
  }
  // Boost sky/water cyan-blue (hue 0.50..0.68)
  if (p.skyBoost && h >= 0.48 && h <= 0.68) {
    s = clamp(s * p.skyBoost);
    h = h + (p.skyShift || 0);
  }
  // Tame / shift foliage greens (hue 0.22..0.42)
  if (p.greenShift && h >= 0.20 && h <= 0.44) {
    h = h + p.greenShift;
    s = clamp(s * (p.greenSat ?? 0.92));
  }

  [ro, go, bo] = hslToRgb(h, s, l);
  return [clamp(ro), clamp(go), clamp(bo)];
}

const EXTRA_SIGNATURE_LUTS = [
  // CHÂN DUNG (+10)
  { id: "douyin_glass_skin", name: "Douyin Glass Skin", sub: "Da kính trong veo sáng mịn", desc: "Tông da thủy tinh sáng trong trẻo chuẩn Douyin, hồng nhẹ ở má, khử ám vàng cực tốt.", genre: ".portrait", badge: "Chân dung", hex: "#FFB5A7", p: { exp: 0.12, contrast: 0.96, fade: 0.03, temp: -0.06, tint: 0.12, sat: 0.96, skinSoft: true, skinBright: 0.05, skinPink: true, sh: [-0.04, 0.02, 0.10], hi: [0.08, 0.03, 0.05] } },
  { id: "iphone18_rose_gold", name: "iPhone 18 Rose Gold", sub: "Photographic Style Hồng Vàng", desc: "Phong cách Photographic Style thế hệ mới: da ấm hồng rạng rỡ, giữ chi tiết vùng sáng cực sang.", genre: ".portrait", badge: "Chân dung", hex: "#F7A8B8", p: { exp: 0.08, contrast: 1.04, temp: 0.12, tint: 0.10, sat: 1.02, skinSoft: true, skinBright: 0.03, skinPink: true, hi: [0.12, 0.05, 0.02] } },
  { id: "seoul_milk_tea", name: "Seoul Milk Tea", sub: "Trà sữa Hàn Quốc dịu mắt", desc: "Màu trà sữa kem be thanh lịch kiểu Seoul, nịnh da nhẹ nhàng hợp chụp quán cafe & dạo phố.", genre: ".portrait", badge: "Chân dung", hex: "#E6CCB2", p: { exp: 0.06, contrast: 0.94, fade: 0.05, temp: 0.16, tint: 0.04, sat: 0.86, skinSoft: true, skinBright: 0.04, sh: [0.08, 0.04, -0.04], hi: [0.10, 0.07, 0.02] } },
  { id: "sakura_spring_skin", name: "Sakura Spring Skin", sub: "Hồng anh đào Nhật trong trẻo", desc: "Tông hồng phấn mùa xuân Nhật Bản, giữ da trắng sáng tinh khôi, trời xanh dịu nhẹ.", genre: ".portrait", badge: "Chân dung", hex: "#FFC8DD", p: { exp: 0.14, contrast: 0.93, fade: 0.04, temp: -0.05, tint: 0.18, sat: 0.94, skinSoft: true, skinBright: 0.045, skinPink: true, skyBoost: 1.08, hi: [0.12, 0.04, 0.08] } },
  { id: "warm_apricot_glow", name: "Warm Apricot Glow", sub: "Da mơ nắng chiều ấm áp", desc: "Tông cam mơ ngọt ngào cho ảnh chân dung nắng chiều, da óng mật không bị xỉn.", genre: ".portrait", badge: "Chân dung", hex: "#FFAD87", p: { exp: 0.05, contrast: 1.02, fade: 0.02, temp: 0.24, tint: 0.05, sat: 1.04, skinSoft: true, skinBright: 0.025, hi: [0.16, 0.08, -0.04] } },
  { id: "cantonese_film_girl", name: "Cantonese Film Girl", sub: "Nàng thơ phim Quảng Đông", desc: "Màu phim Hồng Kông / Quảng Đông dịu nhẹ với bóng xanh lục cổ điển và da trắng sáng.", genre: ".portrait", badge: "Chân dung", hex: "#95D5B2", p: { exp: 0.04, contrast: 1.03, fade: 0.05, temp: 0.04, tint: -0.10, sat: 0.92, skinSoft: true, skinBright: 0.04, sh: [-0.08, 0.10, 0.04], hi: [0.08, 0.06, -0.02] } },
  { id: "clean_beauty_studio", name: "Clean Beauty Studio", sub: "Ảnh Profile Studio chuẩn màu", desc: "Tái tạo da trung thực sạch sẽ, tương phản mềm mại như đèn softbox studio chuyên nghiệp.", genre: ".portrait", badge: "Chân dung", hex: "#FDE2E4", p: { exp: 0.08, contrast: 1.05, fade: 0.01, temp: 0.03, tint: 0.06, sat: 0.96, skinSoft: true, skinBright: 0.03, skinPink: true } },
  { id: "champagne_backlit", name: "Champagne Backlit", sub: "Ngược nắng vàng sâm panh", desc: "Cứu sáng khuôn mặt khi chụp ngược nắng, biến nắng tóc thành ánh vàng sâm panh cực ảo.", genre: ".portrait", badge: "Chân dung", hex: "#F3D58D", p: { exp: 0.14, contrast: 0.92, fade: 0.06, temp: 0.22, tint: 0.02, sat: 0.95, skinSoft: true, skinBright: 0.04, hi: [0.18, 0.14, 0.02], sh: [0.06, 0.04, -0.02] } },
  { id: "velvet_peach_matte", name: "Velvet Peach Matte", sub: "Đào lì mịn kiểu tạp chí", desc: "Tông đào lì êm dịu, giảm tương phản gắt, tạo cảm giác ảnh chụp film medium format.", genre: ".portrait", badge: "Chân dung", hex: "#F4A261", p: { exp: 0.06, contrast: 0.95, fade: 0.06, temp: 0.14, tint: 0.08, sat: 0.90, skinSoft: true, skinBright: 0.03, skinPink: true } },
  { id: "kyoto_geisha_porcelain", name: "Kyoto Porcelain", sub: "Da sứ trắng mịn phong cách Nhật", desc: "Sắc da trắng sứ thanh thoát, bóng xanh dịu mắt hợp chụp vườn Nhật & kiến trúc gỗ.", genre: ".portrait", badge: "Chân dung", hex: "#E8E8E4", p: { exp: 0.12, contrast: 0.94, fade: 0.04, temp: -0.10, tint: 0.05, sat: 0.85, skinSoft: true, skinBright: 0.055, greenShift: 0.04, greenSat: 0.80, sh: [-0.04, 0.04, 0.09] } },

  // VIỆT NAM (+8)
  { id: "phuyen_sunny_wind", name: "Phú Yên Nắng Gió", sub: "Hoa vàng cỏ xanh & biển biếc", desc: "Màu nắng vàng rực rỡ kết hợp xanh biển Phú Yên trong vắt, chụp ngoại cảnh cực đã mắt.", genre: ".vietnam", badge: "Việt Nam", hex: "#52B788", p: { exp: 0.06, contrast: 1.08, temp: 0.10, sat: 1.12, skyBoost: 1.22, greenShift: -0.02, greenSat: 1.08, hi: [0.10, 0.08, -0.02] } },
  { id: "ninhbinh_trangan", name: "Ninh Bình Tràng An", sub: "Sơn thủy hữu tình xanh trầm", desc: "Tông xanh lục bảo trầm lắng của núi đá vôi & sông Tràng An, giàu chiều sâu điện ảnh.", genre: ".vietnam", badge: "Việt Nam", hex: "#2D6A4F", p: { exp: -0.02, contrast: 1.10, fade: 0.03, temp: -0.04, tint: -0.06, sat: 0.96, greenShift: 0.04, greenSat: 0.88, sh: [-0.08, 0.08, 0.06] } },
  { id: "hue_imperial_calm", name: "Huế Cố Đô Trầm", sub: "Hoài niệm tường vàng & rêu phong", desc: "Sắc vàng trầm cổ kính của Đại Nội Huế hòa cùng rêu xanh tĩnh lặng, đậm chất thơ.", genre: ".vietnam", badge: "Việt Nam", hex: "#D4A373", p: { exp: -0.03, contrast: 1.04, fade: 0.05, temp: 0.18, tint: 0.03, sat: 0.88, greenShift: 0.03, greenSat: 0.78, sh: [0.06, 0.02, -0.06] } },
  { id: "cantho_mekong_morning", name: "Cần Thơ Sớm Mai", sub: "Nắng sớm sông nước ấm áp", desc: "Màu sáng sớm miền Tây tươi tắn, nắng ấm trên sông và sắc trái cây rực rỡ tự nhiên.", genre: ".vietnam", badge: "Việt Nam", hex: "#F4A261", p: { exp: 0.06, contrast: 1.06, temp: 0.16, sat: 1.10, greenShift: -0.01, greenSat: 1.02, hi: [0.12, 0.08, -0.03] } },
  { id: "vungtau_golden_coast", name: "Vũng Tàu Chiều Tà", sub: "Hoàng hôn bờ biển cam hồng", desc: "Chiều biển Vũng Tàu rực nắng vàng cam, bầu trời chuyển hồng tím cực lãng mạn.", genre: ".vietnam", badge: "Việt Nam", hex: "#FF7B54", p: { exp: 0.02, contrast: 1.08, temp: 0.28, tint: 0.10, sat: 1.12, skyBoost: 1.10, hi: [0.18, 0.06, 0.02], sh: [-0.04, 0.02, 0.12] } },
  { id: "mocchau_blossom", name: "Mộc Châu Mùa Hoa", sub: "Sương sớm hoa mận trắng hồng", desc: "Sáng trong sương núi Tây Bắc, nổi bật sắc trắng tinh khôi hoa mận và nắng nhẹ cao nguyên.", genre: ".vietnam", badge: "Việt Nam", hex: "#A8DADC", p: { exp: 0.12, contrast: 0.96, fade: 0.04, temp: -0.06, tint: 0.06, sat: 0.96, skinSoft: true, skinBright: 0.03, skyBoost: 1.14, greenSat: 0.90 } },
  { id: "taybac_cloud_hunt", name: "Tây Bắc Săn Mây", sub: "Biển mây xanh lam & nắng sớm", desc: "Tách khối biển mây Tà Xùa rõ nét, sắc xanh núi rừng hùng vĩ và tia nắng bình minh vàng.", genre: ".vietnam", badge: "Việt Nam", hex: "#457B9D", p: { exp: 0.03, contrast: 1.14, temp: -0.05, sat: 1.05, skyBoost: 1.20, sh: [-0.08, 0.02, 0.12], hi: [0.14, 0.09, 0.0] } },
  { id: "condao_emerald_bay", name: "Côn Đảo Xanh Ngọc", sub: "Nước biển xanh ngọc bích trong vắt", desc: "Kéo sắc nước biển Côn Đảo sang xanh ngọc lục bảo cực kỳ trong trẻo và sang trọng.", genre: ".vietnam", badge: "Việt Nam", hex: "#00B4D8", p: { exp: 0.07, contrast: 1.08, temp: -0.08, sat: 1.14, skyBoost: 1.28, skyShift: -0.03, hi: [0.06, 0.08, 0.06] } },

  // TRỜI & BIỂN (+6)
  { id: "maldives_aqua_clear", name: "Maldives Aqua", sub: "Biển ngọc sáng trong nhiệt đới", desc: "Biến nước biển và bầu trời thành xanh ngọc bích Maldives sáng trong, cát trắng sạch.", genre: ".sky", badge: "Trời & Biển", hex: "#00E5FF", p: { exp: 0.10, contrast: 1.06, temp: -0.10, sat: 1.15, skyBoost: 1.32, skyShift: -0.04 } },
  { id: "santorini_crisp_blue", name: "Santorini Crisp", sub: "Trắng tinh & xanh Địa Trung Hải", desc: "Mái vòm xanh Cobalt rực rỡ cùng tường trắng tinh khôi, cực sạch khi chụp biển & trời nắng.", genre: ".sky", badge: "Trời & Biển", hex: "#0077B6", p: { exp: 0.10, contrast: 1.12, temp: -0.12, sat: 1.10, skyBoost: 1.30, skyShift: 0.02, hi: [0.04, 0.04, 0.08] } },
  { id: "fuji_mountain_mist", name: "Mt. Fuji Mist", sub: "Trời xanh nhạt & tuyết trắng Nhật", desc: "Tông xanh phấn nhẹ chuẩn ảnh du lịch núi Phú Sĩ, mây trời mềm mại và thanh bình.", genre: ".sky", badge: "Trời & Biển", hex: "#90E0EF", p: { exp: 0.08, contrast: 0.98, fade: 0.04, temp: -0.14, sat: 0.94, skyBoost: 1.16, sh: [-0.04, 0.03, 0.10] } },
  { id: "golden_hour_meadow", name: "Golden Meadow", sub: "Đồng cỏ nắng mật ong rực rỡ", desc: "Nhuộm vàng nắng chiều lên cỏ cây và mây trời, cực đẹp lúc 16h30–17h30.", genre: ".sky", badge: "Trời & Biển", hex: "#FFB703", p: { exp: 0.04, contrast: 1.08, temp: 0.30, sat: 1.10, greenShift: -0.05, greenSat: 0.94, hi: [0.20, 0.12, -0.06] } },
  { id: "iceland_glacial_slate", name: "Iceland Glacier", sub: "Xanh băng lạnh kỳ vĩ Bắc Âu", desc: "Tông xanh băng lạnh và xám đá núi lửa tương phản cao cho ảnh thiên nhiên hùng vĩ.", genre: ".sky", badge: "Trời & Biển", hex: "#6C8EAD", p: { exp: -0.04, contrast: 1.16, fade: 0.02, temp: -0.22, sat: 0.84, skyBoost: 1.12, sh: [-0.08, 0.02, 0.14] } },
  { id: "amalfi_lemon_coast", name: "Amalfi Coast", sub: "Mùa hè nước Ý nắng ấm rực rỡ", desc: "Sắc nắng Địa Trung Hải tươi vui, xanh biển sâu và vàng ấm rực rỡ kiểu postcard Ý.", genre: ".sky", badge: "Trời & Biển", hex: "#FFD166", p: { exp: 0.06, contrast: 1.10, temp: 0.16, sat: 1.16, skyBoost: 1.24, hi: [0.12, 0.10, -0.04] } },

  // HỆ MÁY ẢNH (+6)
  { id: "leica_sl3_classic", name: "Leica SL3 Classic", sub: "Tương phản sâu sang trọng Đức", desc: "Giả lập Leica SL3: vùng tối sâu đen chắc chắn, trung tính chuẩn xác, đỏ và vàng trầm sang.", genre: ".cameraBrand", badge: "Hệ máy ảnh", hex: "#E63946", p: { exp: -0.02, contrast: 1.16, temp: 0.05, sat: 0.95, sh: [-0.03, -0.02, 0.03], hi: [0.06, 0.04, 0.0] } },
  { id: "sigma_fp_teal_orange", name: "Sigma fp T&O", sub: "Color Mode Teal & Orange gốc", desc: "Mô phỏng chế độ màu huyền thoại trên Sigma fp: xanh lam mòng két kết hợp cam điện ảnh.", genre: ".cameraBrand", badge: "Hệ máy ảnh", hex: "#2A9D8F", p: { exp: 0.0, contrast: 1.14, temp: 0.08, sat: 1.06, sh: [-0.14, 0.06, 0.14], hi: [0.16, 0.06, -0.10] } },
  { id: "hasselblad_x2d_vivid", name: "Hasselblad HNCS+", sub: "Medium Format sâu khối 16-bit", desc: "Khoa học màu HNCS nổi tiếng: chuyển sắc cực mịn, lá xanh tự nhiên không gắt, da sang trọng.", genre: ".cameraBrand", badge: "Hệ máy ảnh", hex: "#F4D35E", p: { exp: 0.04, contrast: 1.06, temp: 0.04, sat: 1.02, skinSoft: true, skinBright: 0.02, greenShift: 0.02, greenSat: 0.92 } },
  { id: "fuji_classic_neg_plus", name: "Fuji Classic Neg+", sub: "Phim âm bản đường phố Fuji X", desc: "Giả lập Classic Negative đậm đà: đỏ gạch, xanh rêu cổ điển và tương phản đường phố cực cuốn.", genre: ".cameraBrand", badge: "Hệ máy ảnh", hex: "#E76F51", p: { exp: -0.02, contrast: 1.14, fade: 0.03, temp: 0.06, tint: -0.05, sat: 0.96, greenShift: 0.05, greenSat: 0.82, sh: [-0.06, 0.06, 0.04], hi: [0.10, 0.05, -0.04] } },
  { id: "canon_r5_portrait", name: "Canon R5 II Skin", sub: "Tông da hồng hào đặc trưng Canon", desc: "Mô phỏng màu Canon EOS R5 Mark II: da hồng ấm tươi tắn, ảnh trong và nổi khối.", genre: ".cameraBrand", badge: "Hệ máy ảnh", hex: "#FF6B6B", p: { exp: 0.06, contrast: 1.06, temp: 0.08, tint: 0.08, sat: 1.04, skinSoft: true, skinBright: 0.025, skinPink: true } },
  { id: "nikon_zf_rich_tone", name: "Nikon Zf Rich Tone", sub: "Sắc màu đậm sâu cổ điển Nikon", desc: "Màu Nikon Rich Tone Portrait: chi tiết vùng sáng cực tốt, sắc độ dày dặn và ấm áp.", genre: ".cameraBrand", badge: "Hệ máy ảnh", hex: "#FFD60A", p: { exp: 0.02, contrast: 1.08, temp: 0.10, sat: 1.05, skinSoft: true, skinBright: 0.02, sh: [0.02, 0.0, -0.03] } },

  // FILM & Y2K (+6)
  { id: "kodak_vision3_50d", name: "Kodak Vision3 50D", sub: "Phim điện ảnh ban ngày siêu mịn", desc: "Cuộn phim nhựa 50D ban ngày sắc nét tuyệt đối, màu trong trẻo và dải sáng cực mượt.", genre: ".film", badge: "Film & Y2K", hex: "#F9C74F", p: { exp: 0.05, contrast: 1.07, fade: 0.02, temp: 0.09, sat: 1.05, skyBoost: 1.10, hi: [0.08, 0.06, -0.02] } },
  { id: "fuji_natura_1600", name: "Fuji Natura 1600", sub: "Phim chụp tối huyền thoại Nhật", desc: "Cuộn phim ISO 1600 trứ danh của Fujifilm: ấm nhẹ trong nhà, shadow xanh ngả phấn cổ điển.", genre: ".film", badge: "Film & Y2K", hex: "#90BE6D", p: { exp: 0.06, contrast: 0.96, fade: 0.07, temp: 0.10, tint: -0.06, sat: 0.92, sh: [-0.04, 0.09, 0.08], hi: [0.10, 0.07, 0.0] } },
  { id: "ilford_color_vintage", name: "Retro 1988 Film", sub: "Ảnh phim gia đình thập niên 80", desc: "Sắc ấm vàng rơm và đỏ cam hoài niệm như cuốn album phim chụp năm 1988.", genre: ".film", badge: "Film & Y2K", hex: "#F8961E", p: { exp: 0.02, contrast: 1.02, fade: 0.08, temp: 0.24, tint: -0.02, sat: 0.88, sh: [0.08, 0.04, -0.08], hi: [0.14, 0.10, -0.05] } },
  { id: "sony_cybershot_2006", name: "Cyber-shot 2006", sub: "Máy ảnh KTS CCD lạnh hoài cổ", desc: "Chất ảnh CCD 2006 hơi ngả xanh lạnh, flash trắng gắt cực trend giới trẻ Y2K.", genre: ".film", badge: "Film & Y2K", hex: "#72EFDD", p: { exp: 0.06, contrast: 1.14, fade: 0.03, temp: -0.14, tint: -0.04, sat: 1.06, sh: [-0.06, 0.06, 0.12], hi: [0.05, 0.08, 0.10] } },
  { id: "canon_ixus_y2k", name: "Canon IXUS Y2K", sub: "Digicam bỏ túi da hồng sáng", desc: "Chất máy ảnh bỏ túi Canon IXUS: ảnh sáng rực, da hồng trẻ trung, chút ám xanh nhẹ vùng tối.", genre: ".film", badge: "Film & Y2K", hex: "#FF99C8", p: { exp: 0.10, contrast: 1.08, fade: 0.03, temp: -0.04, tint: 0.10, sat: 1.08, skinSoft: true, skinBright: 0.03, skinPink: true } },
  { id: "cinestill_400d_warm", name: "CineStill 400D+", sub: "Phim đa dụng ấm vàng điện ảnh", desc: "Cuộn CineStill 400D đa dụng cả ngày lẫn đêm, vùng sáng ấm hồng nhẹ rất nịnh mắt.", genre: ".film", badge: "Film & Y2K", hex: "#F3722C", p: { exp: 0.03, contrast: 1.08, fade: 0.04, temp: 0.16, tint: 0.04, sat: 1.04, sh: [-0.06, 0.04, 0.08], hi: [0.16, 0.06, 0.02] } },

  // CƯỚI & CAFE (+6)
  { id: "minimalist_white_cafe", name: "Minimalist Cafe", sub: "Quán cafe trắng sáng tối giản", desc: "Giữ tường trắng sạch sẽ không ám vàng, đồ uống và bánh nổi bật cực đẹp kiểu Hàn.", genre: ".cafeWedding", badge: "Cưới & Cafe", hex: "#EAE2B7", p: { exp: 0.12, contrast: 0.98, fade: 0.03, temp: -0.05, sat: 0.88, skinSoft: true, skinBright: 0.03 } },
  { id: "matcha_wood_warmth", name: "Matcha & Wood", sub: "Cafe gỗ nâu & trà xanh Nhật", desc: "Tôn chất gỗ nâu ấm và sắc xanh Matcha dịu mắt, cực hợp chụp bàn cafe chill.", genre: ".cafeWedding", badge: "Cưới & Cafe", hex: "#A3B18A", p: { exp: 0.02, contrast: 1.04, fade: 0.04, temp: 0.14, tint: -0.04, sat: 0.94, greenShift: 0.02, greenSat: 0.96, sh: [0.06, 0.04, -0.04] } },
  { id: "seoul_bakery_cream", name: "Seoul Bakery", sub: "Bánh ngọt kem bơ mềm mịn", desc: "Sắc kem bơ ngọt ngào ấm áp giúp đồ ăn, bánh ngọt và cà phê trông siêu hấp dẫn.", genre: ".cafeWedding", badge: "Cưới & Cafe", hex: "#F6BD60", p: { exp: 0.08, contrast: 1.02, fade: 0.03, temp: 0.18, tint: 0.04, sat: 1.06, hi: [0.12, 0.09, 0.0] } },
  { id: "parisian_bistro_amber", name: "Paris Bistro", sub: "Đèn vàng cổ điển quán Pháp", desc: "Ánh đèn vàng hổ phách trầm ấm sang trọng cho quán rượu, cafe tối và hẹn hò.", genre: ".cafeWedding", badge: "Cưới & Cafe", hex: "#DDA15E", p: { exp: -0.02, contrast: 1.12, fade: 0.04, temp: 0.26, tint: 0.02, sat: 0.96, sh: [0.08, 0.02, -0.08], hi: [0.18, 0.10, -0.04] } },
  { id: "luxury_editorial_wedding", name: "Luxury Wedding", sub: "Ảnh cưới sang trọng trắng tinh", desc: "Váy cưới trắng tinh khiết, màu da sang trọng, bóng tối sâu vừa phải kiểu phóng sự cưới.", genre: ".cafeWedding", badge: "Cưới & Cafe", hex: "#F8EDEB", p: { exp: 0.08, contrast: 1.06, fade: 0.02, temp: 0.04, tint: 0.05, sat: 0.92, skinSoft: true, skinBright: 0.03, greenShift: 0.04, greenSat: 0.78 } },
  { id: "pastel_garden_bride", name: "Garden Bride", sub: "Cưới sân vườn nắng trong pastel", desc: "Màu lá xanh pastel nhẹ nhàng, ánh sáng bồng bềnh cực thơ cho ảnh cưới ngoại cảnh.", genre: ".cafeWedding", badge: "Cưới & Cafe", hex: "#CCD5AE", p: { exp: 0.12, contrast: 0.94, fade: 0.05, temp: 0.06, tint: 0.06, sat: 0.90, skinSoft: true, skinBright: 0.04, greenShift: 0.03, greenSat: 0.80 } },

  // ĐƯỜNG PHỐ (+6)
  { id: "shibuya_street_cool", name: "Shibuya Cool", sub: "Đường phố Tokyo xanh lạnh hiện đại", desc: "Màu phố Nhật xanh thép mát lạnh, tương phản sắc nét làm nổi bật biển hiệu & outfit.", genre: ".street", badge: "Đường phố", hex: "#4CC9F0", p: { exp: 0.0, contrast: 1.14, temp: -0.16, tint: 0.02, sat: 0.96, sh: [-0.08, 0.02, 0.12] } },
  { id: "nyc_concrete_35", name: "NYC Concrete 35", sub: "Bê tông New York bụi bặm 35mm", desc: "Tông xám xi măng lạnh kết hợp tương phản mạnh cực ngầu cho chụp kiến trúc & streetstyle.", genre: ".street", badge: "Đường phố", hex: "#8D99AE", p: { exp: -0.02, contrast: 1.18, fade: 0.03, temp: -0.08, sat: 0.76, sh: [-0.04, 0.0, 0.06] } },
  { id: "saigon_rainy_asphalt", name: "Sài Gòn Sau Mưa", sub: "Mặt đường ướt ánh đèn cực chill", desc: "Tôn độ bóng mặt đường sau cơn mưa với bóng xanh lam và điểm sáng vàng ấm.", genre: ".street", badge: "Đường phố", hex: "#48CAE4", p: { exp: -0.04, contrast: 1.16, temp: -0.08, tint: -0.04, sat: 1.02, sh: [-0.10, 0.04, 0.14], hi: [0.14, 0.08, -0.04] } },
  { id: "monocle_clean_editorial", name: "Monocle Magazine", sub: "Tạp chí thiết kế sắc sảo sạch sẽ", desc: "Tông màu báo in Monocle tinh tế: cân bằng trắng chuẩn, màu trung tính hiện đại.", genre: ".street", badge: "Đường phố", hex: "#E9C46A", p: { exp: 0.04, contrast: 1.08, fade: 0.02, temp: 0.06, sat: 0.90 } },
  { id: "urban_olive_grit", name: "Urban Olive", sub: "Phố xá tông xanh rêu quân đội", desc: "Sắc xanh olive trầm cá tính, cực hợp ảnh OOTD nam tính, xe máy, thời trang streetwear.", genre: ".street", badge: "Đường phố", hex: "#606C38", p: { exp: -0.04, contrast: 1.14, fade: 0.04, temp: 0.08, tint: -0.08, sat: 0.84, greenShift: 0.04, greenSat: 0.85, sh: [-0.04, 0.06, -0.04] } },
  { id: "ootd_crisp_neutral", name: "OOTD Crisp Pro", sub: "Chụp đồ thời trang chuẩn màu vải", desc: "Giữ đúng 100% màu quần áo, tăng độ trong và độ nổi khối để đăng Instagram / TikTok.", genre: ".street", badge: "Đường phố", hex: "#EDF2F4", p: { exp: 0.06, contrast: 1.10, temp: 0.0, sat: 1.02, skinSoft: true, skinBright: 0.02 } },

  // CHỤP ĐÊM (+6)
  { id: "tokyo_midnight_cyan", name: "Tokyo Midnight", sub: "Phố đêm xanh Cyan sâu hun hút", desc: "Biến bầu trời và bóng đêm thành xanh Cyan đậm, giữ ánh đèn đường rực rỡ không bị bệt.", genre: ".night", badge: "Chụp đêm", hex: "#00F5D4", p: { exp: -0.02, contrast: 1.18, temp: -0.18, tint: -0.05, sat: 1.12, sh: [-0.14, 0.06, 0.16], hi: [0.10, 0.04, 0.08] } },
  { id: "neon_cyberpunk_pink", name: "Cyberpunk Magenta", sub: "Neon hồng tím rực lửa phố đêm", desc: "Kéo đèn biển hiệu đêm sang sắc hồng tím Cyberpunk kết hợp bóng xanh điện cực cháy.", genre: ".night", badge: "Chụp đêm", hex: "#FF007F", p: { exp: 0.0, contrast: 1.18, temp: -0.10, tint: 0.24, sat: 1.24, sh: [-0.12, 0.0, 0.18], hi: [0.18, -0.04, 0.16] } },
  { id: "warm_streetlamp_3200k", name: "Streetlamp 3200K", sub: "Đèn đường vàng ấm đêm lãng mạn", desc: "Giữ trọn hơi ấm ánh đèn đường vàng 3200K, cho ảnh đêm có chiều sâu ấm áp không lạnh lẽo.", genre: ".night", badge: "Chụp đêm", hex: "#F77F00", p: { exp: 0.0, contrast: 1.14, fade: 0.03, temp: 0.26, sat: 1.06, sh: [-0.04, 0.0, 0.06], hi: [0.20, 0.10, -0.06] } },
  { id: "rainy_night_reflection", name: "Rainy Night Glow", sub: "Đêm mưa phản chiếu xanh vàng", desc: "Độ tương phản mạnh tôn ánh đèn loang trên vũng nước mưa đêm, đậm chất phim noir hiện đại.", genre: ".night", badge: "Chụp đêm", hex: "#4361EE", p: { exp: -0.04, contrast: 1.20, temp: -0.12, sat: 1.10, sh: [-0.10, 0.02, 0.16], hi: [0.16, 0.08, -0.02] } },
  { id: "bar_jazz_amber", name: "Jazz Lounge Amber", sub: "Quán bar tối sang trọng hổ phách", desc: "Tông tối hổ phách quý phái hợp chụp ly cocktail, quán pub ánh đèn mờ và chân dung đêm.", genre: ".night", badge: "Chụp đêm", hex: "#BC6C25", p: { exp: -0.03, contrast: 1.12, fade: 0.05, temp: 0.24, tint: 0.04, sat: 0.94, sh: [0.06, 0.0, -0.08], hi: [0.18, 0.08, -0.04] } },
  { id: "moonlight_silver_night", name: "Moonlight Silver", sub: "Ánh trăng bạc đêm tĩnh lặng", desc: "Sắc xanh bạc thanh lạnh kiểu ánh trăng rọi, rất điện ảnh khi chụp đêm ngoài trời.", genre: ".night", badge: "Chụp đêm", hex: "#ADB5BD", p: { exp: 0.02, contrast: 1.12, fade: 0.03, temp: -0.24, sat: 0.68, sh: [-0.08, 0.0, 0.12], hi: [0.04, 0.06, 0.12] } },

  // ĐIỆN ẢNH (+4)
  { id: "oppenheimer_imax_65", name: "Oppenheimer 65mm", sub: "Phim IMAX 65mm tương phản uy lực", desc: "Sắc cam cháy và bóng xanh đen đậm chất Christopher Nolan IMAX 65mm cực kỳ điện ảnh.", genre: ".cinema", badge: "Điện ảnh", hex: "#D62828", p: { exp: -0.03, contrast: 1.22, fade: 0.02, temp: 0.14, sat: 0.96, sh: [-0.10, -0.02, 0.08], hi: [0.18, 0.08, -0.08] } },
  { id: "lalaland_twilight", name: "La La Land Dusk", sub: "Hoàng hôn tím xanh phim ca nhạc", desc: "Bầu trời chạng vạng xanh tím mộng mơ pha ánh đèn vàng rực rỡ kiểu La La Land.", genre: ".cinema", badge: "Điện ảnh", hex: "#7209B7", p: { exp: 0.02, contrast: 1.12, temp: -0.06, tint: 0.18, sat: 1.18, sh: [-0.08, -0.02, 0.18], hi: [0.16, 0.10, -0.02] } },
  { id: "interstellar_deep_blue", name: "Interstellar Blue", sub: "Xanh sâu khoa học viễn tưởng", desc: "Vùng tối xanh thẫm không gian kết hợp điểm sáng trắng ấm giàu cảm xúc.", genre: ".cinema", badge: "Điện ảnh", hex: "#023E8A", p: { exp: -0.02, contrast: 1.16, fade: 0.02, temp: -0.18, sat: 0.92, sh: [-0.12, 0.0, 0.16], hi: [0.10, 0.08, 0.02] } },
  { id: "ghibli_summer_anime", name: "Ghibli Summer", sub: "Mùa hè hoạt hình Nhật trong rực", desc: "Mây trắng rực rỡ, trời xanh ngọc và cỏ xanh tươi như khung hình phim Studio Ghibli.", genre: ".cinema", badge: "Điện ảnh", hex: "#06D6A0", p: { exp: 0.09, contrast: 1.06, temp: 0.04, sat: 1.20, skyBoost: 1.26, greenShift: -0.01, greenSat: 1.16, hi: [0.10, 0.10, 0.02] } },

  // ĐEN TRẮNG (+4)
  { id: "daido_moriyama_bw", name: "Daido Street B&W", sub: "Đen trắng tương phản gắt Nhật", desc: "Phong cách nhiếp ảnh đường phố Daido Moriyama: đen sâu tuyền, trắng gắt đầy kịch tính.", genre: ".bw", badge: "Đen trắng", hex: "#FFFFFF", p: { bw: true, bwMix: [0.35, 0.55, 0.10], bwCon: 1.48, fade: 0.0 } },
  { id: "salgado_drama_bw", name: "Salgado Drama B&W", sub: "Đen trắng nghệ thuật khối 3D", desc: "Giả lập ảnh đen trắng Sebastião Salgado: bầu trời sâu thẫm, khối ánh sáng cực kỳ nổi bật.", genre: ".bw", badge: "Đen trắng", hex: "#CED4DA", p: { bw: true, bwMix: [0.46, 0.44, 0.10], bwCon: 1.32, fade: 0.01 } },
  { id: "leica_q3_silver_bw", name: "Leica Q3 Silver", sub: "Đen trắng tông bạc mượt mà", desc: "Chuyển sắc xám bạc tinh tế không bệt vùng tối, chụp chân dung đen trắng cực có hồn.", genre: ".bw", badge: "Đen trắng", hex: "#DEE2E6", p: { bw: true, bwMix: [0.28, 0.60, 0.12], bwCon: 1.14, fade: 0.04, bwTone: [-0.01, 0.0, 0.015] } },
  { id: "noir_warm_selenium_bw", name: "Selenium Darkroom", sub: "Đen trắng phòng tối ấm nhẹ", desc: "Đen trắng rửa buồng tối có sắc nâu bạc selenium ấm nhẹ vô cùng sang trọng.", genre: ".bw", badge: "Đen trắng", hex: "#B0A89F", p: { bw: true, bwMix: [0.32, 0.56, 0.12], bwCon: 1.24, fade: 0.03, bwTone: [0.02, 0.01, -0.015] } },
];

for (const item of EXTRA_SIGNATURE_LUTS) {
  const fileName = `NDL_${item.id}.cube`;
  writeCubeFile(path.join(outDir, fileName), item.name, 17, (r, g, b) => applyParametricGrade(r, g, b, item.p));
  countsByGenre[item.genre] = (countsByGenre[item.genre] || 0) + 1;
  swiftEntries.push(`        LUTPreset(
            id: "${item.id}",
            name: "${item.name}",
            subtitle: "${item.sub}",
            detailHint: "${item.desc}",
            category: "${item.badge}",
            genre: ${item.genre},
            fileName: "${fileName}",
            isBuiltIn: true,
            accentHex: "${item.hex}"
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
