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
const frameCount = 8;
const cell = 192;
const height = 208;
const width = cell * frameCount;

function docSvg(frame) {
  const progress = frame / (frameCount - 1);
  const x = 20 + progress * 70;
  const y = 34 + progress * 28;
  const scale = 1 - progress * 0.45;
  const opacity = frame > 6 ? 0.62 : 1;
  const bite = frame >= 5
    ? `<circle cx="40" cy="10" r="9" fill="#EAF2EF"/>`
    : "";

  return `<g transform="translate(${x} ${y}) rotate(${-12 + progress * 18}) scale(${scale})" opacity="${opacity}">
    <rect x="0" y="0" width="42" height="54" rx="7" fill="#FFFFFF" stroke="#B9C9CB" stroke-width="2"/>
    <path d="M30 0 L42 12 L30 12 Z" fill="#E7EFF0"/>
    <rect x="9" y="20" width="23" height="3" rx="1.5" fill="#82979B"/>
    <rect x="9" y="29" width="27" height="3" rx="1.5" fill="#A9B9BC"/>
    <rect x="9" y="38" width="18" height="3" rx="1.5" fill="#A9B9BC"/>
    ${bite}
  </g>`;
}

let svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">`;

for (let i = 0; i < frameCount; i += 1) {
  const x = i * cell;
  const chew = i % 2 === 0 ? -2 : 2;
  const scale = i >= 4 ? 1.05 : 1;
  svg += `<g transform="translate(${x} 0)">
    ${docSvg(i)}
    <g transform="translate(18 25) rotate(${chew} 96 82) scale(${scale})">
      <image href="${otterUri}" x="0" y="0" width="156" height="156" preserveAspectRatio="xMidYMid meet"/>
    </g>
    ${i >= 5 ? `<circle cx="91" cy="86" r="5" fill="#FFFFFF" opacity="0.92"/>` : ""}
  </g>`;
}

svg += "</svg>";

async function run() {
  const pngPath = path.join(appAssetDir, "otter-eating-strip.png");
  const resourcePngPath = path.join(resourceDir, "otter-eating-strip.png");
  const webpPath = path.join(appAssetDir, "otter-eating-strip.webp");
  await sharp(Buffer.from(svg)).png().toFile(pngPath);
  await sharp(Buffer.from(svg)).webp({ quality: 95 }).toFile(webpPath);
  fs.copyFileSync(pngPath, resourcePngPath);
  console.log(pngPath);
  console.log(webpPath);
  console.log(resourcePngPath);
}

run().catch((error) => {
  console.error(error);
  process.exit(1);
});

