import fs from "fs";
import path from "path";
import { createRequire } from "module";

const require = createRequire(import.meta.url);
global.window = {};
require("D:/AGENT LUONG/Projects/zve10-lut-studio/static/luts.js");

const engine = global.window.LUTEngine;
const outDir = "D:/AGENT LUONG/Projects/LuminaProCamera/Resources/LUTs";
fs.mkdirSync(outDir, { recursive: true });

const PICK = [
  { id: "tokyo-airy", file: "TokyoAiryBlue.cube" },
  { id: "seoul-soft-portrait", file: "SeoulSoftPortrait.cube" },
  { id: "dalat-misty", file: "DalatMistyPine.cube" },
  { id: "cafe-warm-cozy", file: "CafeWarmCozy.cube" },
  { id: "fuji-classic-neg", file: "FujiClassicNeg.cube" },
  { id: "fuji-eterna-cinema", file: "FujiEternaCinema.cube" },
  { id: "kodak-gold-200", file: "KodakGold200.cube" },
  { id: "sony-clean-vlog", file: "SonyCleanVlog.cube" },
];

for (const item of PICK) {
  const meta = engine.BUILTIN_LUTS.find((x) => x.id === item.id);
  if (!meta) {
    console.warn("Missing LUT:", item.id);
    continue;
  }
  const lut = engine.getBuiltinLUT(item.id);
  const size = lut.size;
  const data = lut.data;
  const lines = [
    `# Exported from ZV-E10 LUT Studio`,
    `TITLE "${meta.name.replace(/"/g, "'")}"`,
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
        const ro = (data[idx] / 255).toFixed(6);
        const go = (data[idx + 1] / 255).toFixed(6);
        const bo = (data[idx + 2] / 255).toFixed(6);
        lines.push(`${ro} ${go} ${bo}`);
      }
    }
  }
  const dest = path.join(outDir, item.file);
  fs.writeFileSync(dest, lines.join("\n") + "\n", "utf8");
  console.log(`Exported ${item.file} (${size}^3 from ${meta.name})`);
}
