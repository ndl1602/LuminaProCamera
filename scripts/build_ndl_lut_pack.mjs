import fs from "fs";
import path from "path";
import { createRequire } from "module";

const require = createRequire(import.meta.url);
global.window = {};
require("D:/AGENT LUONG/Projects/zve10-lut-studio/static/luts.js");

const engine = global.window.LUTEngine;
const outDir = "D:/AGENT LUONG/Projects/LuminaProCamera/Resources/LUTs";
fs.mkdirSync(outDir, { recursive: true });

// Export LUTs from zve10-lut-studio (17x17x17 = fast, lightweight, lossless)
const ZVE10_PICKS = [
  { id: "fuji-astia-soft", file: "FujiAstia.cube", title: "Fuji Astia Portrait" },
  { id: "pastel-summer", file: "PastelSummer.cube", title: "Pastel Summer" },
  { id: "fuji-velvia-50", file: "FujiVelvia50.cube", title: "Fuji Velvia 50" },
  { id: "sony-vivid-travel", file: "SonyVividTravel.cube", title: "Sony Vivid Travel" },
  { id: "kyoto-matcha", file: "KyotoMatcha.cube", title: "Kyoto Matcha" },
  { id: "sony-street-grit", file: "SonyStreetGrit.cube", title: "Sony Street Grit" },
  { id: "vintage-70s", file: "Vintage1970s.cube", title: "Vintage 1970s" },
  { id: "cyberpunk-night", file: "CyberpunkNeon.cube", title: "Cyberpunk Neon" },
  { id: "moody-forest", file: "MoodyDarkForest.cube", title: "Moody Dark Forest" },
  { id: "kodak-trix-400", file: "KodakTriX400.cube", title: "Kodak Tri-X 400" },
  { id: "noir-dramatic", file: "NoirDramatic.cube", title: "Noir Dramatic B&W" },
  { id: "fuji-pro-400h", file: "FujiPro400H.cube", title: "Fuji Pro 400H" },
];

for (const item of ZVE10_PICKS) {
  const lut = engine.getBuiltinLUT(item.id);
  const size = lut.size;
  const data = lut.data;
  const lines = [
    `# NDLPro Cam Built-in LUT`,
    `TITLE "${item.title}"`,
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
        lines.push(`${(data[idx] / 255).toFixed(6)} ${(data[idx + 1] / 255).toFixed(6)} ${(data[idx + 2] / 255).toFixed(6)}`);
      }
    }
  }
  fs.writeFileSync(path.join(outDir, item.file), lines.join("\n") + "\n", "utf8");
  console.log(`Exported ${item.file}`);
}

// Generate 2 Cinema Technical LUTs: Sony S-Cinetone & Apple/NDL Log -> Rec.709
function clamp(v, lo = 0, hi = 1) { return v < lo ? lo : (v > hi ? hi : v); }
function writeCustomCube(file, title, fn, size = 17) {
  const lines = [
    `# NDLPro Cam Cinema LUT`,
    `TITLE "${title}"`,
    `DOMAIN_MIN 0.0 0.0 0.0`,
    `DOMAIN_MAX 1.0 1.0 1.0`,
    `LUT_3D_SIZE ${size}`,
  ];
  const inv = 1 / (size - 1);
  for (let b = 0; b < size; b++) {
    for (let g = 0; g < size; g++) {
      for (let r = 0; r < size; r++) {
        const [ro, go, bo] = fn(r * inv, g * inv, b * inv);
        lines.push(`${clamp(ro).toFixed(6)} ${clamp(go).toFixed(6)} ${clamp(bo).toFixed(6)}`);
      }
    }
  }
  fs.writeFileSync(path.join(outDir, file), lines.join("\n") + "\n", "utf8");
  console.log(`Generated ${file}`);
}

// 1. Sony S-Cinetone (natural skin midtones, soft highlight rolloff, subtle cool-neutral shadows)
writeCustomCube("SonySCinetone.cube", "Sony S-Cinetone", (r, g, b) => {
  const roll = (x) => {
    const s = x + 0.16 * Math.sin(2 * Math.PI * (x - 0.5)) * (x * (1 - x) * 2.1);
    return clamp(0.015 + 0.965 * s);
  };
  let ro = roll(r), go = roll(g), bo = roll(b);
  const luma = 0.2126 * ro + 0.7152 * go + 0.0722 * bo;
  // Slightly soft saturation, flattering warm skin midtones, gentle cool shadows
  const mid = 4 * luma * (1 - luma);
  ro = clamp(luma + (ro - luma) * 0.92 + 0.018 * mid - 0.008 * (1 - luma));
  go = clamp(luma + (go - luma) * 0.90 + 0.006 * mid);
  bo = clamp(luma + (bo - luma) * 0.92 - 0.014 * mid + 0.014 * (1 - luma));
  return [ro, go, bo];
});

// 2. Log -> Rec.709 Conversion LUT (for viewing or grading Apple Log / NDL-Log footage)
writeCustomCube("LogToRec709.cube", "Log to Rec.709", (r, g, b) => {
  const expand = (v) => {
    // Inverse flat log curve back to punchy filmic Rec.709
    const unlog = Math.pow(clamp((v - 0.09) / 0.82), 1.65);
    // Filmic ACES rolloff
    const x = unlog * 1.35;
    const a = 2.51, b2 = 0.03, c = 2.43, d = 0.59, e = 0.14;
    const mapped = clamp((x * (a * x + b2)) / (x * (c * x + d) + e));
    return Math.pow(mapped, 1 / 2.2);
  };
  let ro = expand(r), go = expand(g), bo = expand(b);
  const luma = 0.2126 * ro + 0.7152 * go + 0.0722 * bo;
  // Restore natural Rec.709 color saturation
  ro = clamp(luma + (ro - luma) * 1.28);
  go = clamp(luma + (go - luma) * 1.28);
  bo = clamp(luma + (bo - luma) * 1.28);
  return [ro, go, bo];
});
