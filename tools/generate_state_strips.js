const fs = require("fs");
const path = require("path");
const sharp = require("sharp");

const root = process.cwd();
const notoSvg = path.join(root, "assets/references/github/noto-emoji/otter.svg");
const appAssetDir = path.join(root, "assets/app");
const resourceDir = path.join(root, "Sources/OtterPet/Resources");
fs.mkdirSync(appAssetDir, { recursive: true });
fs.mkdirSync(resourceDir, { recursive: true });

function dataUri(file) {
  const svg = fs.readFileSync(file, "utf8");
  return `data:image/svg+xml;base64,${Buffer.from(svg).toString("base64")}`;
}

const otterUri = dataUri(notoSvg);
const frameCount = 6;
const cell = 192;
const height = 208;
const width = cell * frameCount;

const configs = {
  idle: {
    fps: 5,
    accent: (i) => i === 2
      ? `<ellipse cx="79" cy="68" rx="9" ry="2.8" fill="#27282D" opacity="0.88"/>`
      : "",
    transform: (i) => `translate(18 ${26 + Math.sin(i / 5 * Math.PI * 2) * 2}) rotate(${Math.sin(i / 5 * Math.PI * 2) * 1.2} 78 78)`,
  },
  waiting: {
    fps: 6,
    accent: (i) => `<circle cx="${132 + i * 3}" cy="${43 - (i % 2) * 5}" r="${5 + (i % 2)}" fill="#287D71" opacity="0.9"/>`,
    transform: (i) => `translate(${18 + Math.sin(i / 5 * Math.PI * 2) * 3} 25) rotate(${-3 + i * 1.1} 78 78)`,
  },
  thinking: {
    fps: 7,
    accent: (i) => {
      const dots = [0, 1, 2].map((d) => {
        const active = d === i % 3 ? 1 : 0.38;
        return `<circle cx="${124 + d * 15}" cy="${44 - d * 6}" r="5" fill="#287D71" opacity="${active}"/>`;
      }).join("");
      return dots;
    },
    transform: (i) => `translate(18 25) rotate(${i % 2 === 0 ? -1.5 : 1.5} 78 78)`,
  },
  success: {
    fps: 8,
    accent: (i) => `<path d="M123 53 l8 8 l18 -22" fill="none" stroke="#22A06B" stroke-width="8" stroke-linecap="round" stroke-linejoin="round" opacity="${0.55 + i / 12}"/>`,
    transform: (i) => `translate(18 ${25 - Math.max(0, Math.sin(i / 5 * Math.PI)) * 8}) rotate(${Math.sin(i / 5 * Math.PI * 2) * 4} 78 78)`,
  },
  failed: {
    fps: 4,
    accent: (i) => `<path d="M127 41 l22 22 M149 41 l-22 22" stroke="#E15B4F" stroke-width="8" stroke-linecap="round" opacity="${i % 2 === 0 ? 0.95 : 0.55}"/>`,
    transform: (i) => `translate(${18 + (i % 2 === 0 ? -3 : 3)} 26) rotate(${i % 2 === 0 ? -3 : 3} 78 78)`,
  },
  music: {
    fps: 7,
    accent: (i) => `<path d="M134 ${65 - i % 3 * 2} v-30 l24 -5 v30" fill="none" stroke="#5B8DEF" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>
      <circle cx="130" cy="${68 - i % 3 * 2}" r="7" fill="#5B8DEF"/>
      <circle cx="154" cy="${62 - i % 3 * 2}" r="7" fill="#5B8DEF"/>`,
    transform: (i) => `translate(18 25) rotate(${Math.sin(i / 5 * Math.PI * 2) * 4} 78 78)`,
  },
};

function stripSvg(name, config) {
  let svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">`;
  for (let i = 0; i < frameCount; i += 1) {
    const x = i * cell;
    svg += `<g transform="translate(${x} 0)">
      <g transform="${config.transform(i)}">
        <image href="${otterUri}" x="0" y="0" width="156" height="156" preserveAspectRatio="xMidYMid meet"/>
      </g>
      ${config.accent(i)}
    </g>`;
  }
  svg += "</svg>";
  return svg;
}

async function run() {
  const manifest = {};
  for (const [name, config] of Object.entries(configs)) {
    const svg = stripSvg(name, config);
    const pngPath = path.join(appAssetDir, `otter-${name}-strip.png`);
    const resourcePngPath = path.join(resourceDir, `otter-${name}-strip.png`);
    await sharp(Buffer.from(svg)).png().toFile(pngPath);
    fs.copyFileSync(pngPath, resourcePngPath);
    manifest[name] = {
      file: `otter-${name}-strip.png`,
      frames: frameCount,
      fps: config.fps,
      cellWidth: cell,
      cellHeight: height,
    };
    console.log(pngPath);
  }
  fs.writeFileSync(
    path.join(appAssetDir, "otter-state-strips.json"),
    JSON.stringify(manifest, null, 2)
  );
}

run().catch((error) => {
  console.error(error);
  process.exit(1);
});

