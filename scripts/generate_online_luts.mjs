import fs from "fs";
import path from "path";
import { createRequire } from "module";

const require = createRequire(import.meta.url);
global.window = {};
require("D:/AGENT LUONG/Projects/zve10-lut-studio/static/luts.js");

const engine = global.window.LUTEngine;
const outDir = "D:/AGENT LUONG/Projects/LuminaProCamera/online-luts";
fs.mkdirSync(outDir, { recursive: true });

const ONLINE_PICKS = [
  { id: "kyoto-matcha", file: "KyotoMatcha.cube", name: "Kyoto Matcha", subtitle: "Xanh trà Nhật Bản", category: "Asian", accentHex: "#7FB069" },
  { id: "pastel-summer", file: "PastelSummer.cube", name: "Pastel Summer", subtitle: "Nắng hè trong trẻo", category: "Portrait", accentHex: "#FFB5A7" },
  { id: "moody-forest", file: "MoodyDarkForest.cube", name: "Moody Forest", subtitle: "Rừng sâu trầm ấm", category: "Cinema", accentHex: "#3D5A4C" },
  { id: "vintage-70s", file: "Vintage1970s.cube", name: "Vintage 1970s", subtitle: "Hoài cổ thập niên 70", category: "Film", accentHex: "#D4A373" },
  { id: "cyberpunk-night", file: "CyberpunkNeon.cube", name: "Cyberpunk Neon", subtitle: "Đêm tím xanh nổi bật", category: "Night", accentHex: "#C77DFF" },
  { id: "kodak-trix-400", file: "KodakTriX400.cube", name: "Kodak Tri-X 400", subtitle: "Đen trắng hạt cổ điển", category: "B&W", accentHex: "#BDBDBD" },
  { id: "fuji-pro-400h", file: "FujiPro400H.cube", name: "Fuji Pro 400H", subtitle: "Màu film cưới pastel", category: "Film", accentHex: "#9AD1D4" },
  { id: "sony-vivid-travel", file: "SonyVividTravel.cube", name: "Sony Vivid", subtitle: "Du lịch rực rỡ", category: "Sony", accentHex: "#48CAE4" },
];

const catalog = [];

for (const item of ONLINE_PICKS) {
  const meta = engine.BUILTIN_LUTS.find((x) => x.id === item.id);
  if (!meta) continue;
  const lut = engine.getBuiltinLUT(item.id);
  const size = lut.size;
  const data = lut.data;
  const lines = [
    `# LuminaPro Online LUT Store`,
    `TITLE "${item.name}"`,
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
  catalog.push({
    id: `online_${item.id.replace(/-/g, "_")}`,
    name: item.name,
    subtitle: item.subtitle,
    category: item.category,
    fileName: item.file,
    accentHex: item.accentHex,
    downloadURL: `https://raw.githubusercontent.com/ndl1602/LuminaProCamera/main/online-luts/${item.file}`,
  });
}

fs.writeFileSync(
  path.join(outDir, "catalog.json"),
  JSON.stringify({ updatedAt: new Date().toISOString(), luts: catalog }, null, 2) + "\n",
  "utf8"
);
console.log(`Generated ${catalog.length} online LUTs + catalog.json`);
