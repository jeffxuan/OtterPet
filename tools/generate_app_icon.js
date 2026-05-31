const fs = require("fs");
const path = require("path");
const sharp = require("sharp");

const root = process.cwd();
const source = path.join(root, "assets/app/otter-noto.png");
const outDir = path.join(root, "assets/app/icon");
const resourceDir = path.join(root, "Sources/OtterPet/Resources");
const iconsetDir = path.join(outDir, "OtterPet.iconset");

fs.mkdirSync(outDir, { recursive: true });
fs.mkdirSync(resourceDir, { recursive: true });
fs.rmSync(iconsetDir, { recursive: true, force: true });
fs.mkdirSync(iconsetDir, { recursive: true });

const sizes = [
  ["icon_16x16.png", 16],
  ["icon_16x16@2x.png", 32],
  ["icon_32x32.png", 32],
  ["icon_32x32@2x.png", 64],
  ["icon_128x128.png", 128],
  ["icon_128x128@2x.png", 256],
  ["icon_256x256.png", 256],
  ["icon_256x256@2x.png", 512],
  ["icon_512x512.png", 512],
  ["icon_512x512@2x.png", 1024],
];

function roundedRectSvg(size, radius) {
  return Buffer.from(`<svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}" xmlns="http://www.w3.org/2000/svg">
    <rect width="${size}" height="${size}" rx="${radius}" ry="${radius}" fill="#fff"/>
  </svg>`);
}

async function makeIcon(size) {
  const radius = Math.round(size * 0.22);
  const otterSize = Math.round(size * 0.78);
  const otterTop = Math.round(size * 0.12);
  const otterLeft = Math.round((size - otterSize) / 2);

  const bg = Buffer.from(`<svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}" xmlns="http://www.w3.org/2000/svg">
    <defs>
      <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="#F3FBF8"/>
        <stop offset="0.52" stop-color="#B9E4D8"/>
        <stop offset="1" stop-color="#287D71"/>
      </linearGradient>
      <radialGradient id="glow" cx="35%" cy="24%" r="80%">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.90"/>
        <stop offset="0.52" stop-color="#FFFFFF" stop-opacity="0.16"/>
        <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
      </radialGradient>
    </defs>
    <rect width="${size}" height="${size}" rx="${radius}" fill="url(#bg)"/>
    <path d="M ${size * 0.08} ${size * 0.68} C ${size * 0.25} ${size * 0.58}, ${size * 0.43} ${size * 0.78}, ${size * 0.62} ${size * 0.65} S ${size * 0.88} ${size * 0.56}, ${size * 0.98} ${size * 0.72} L ${size} ${size} L 0 ${size} Z" fill="#0F5E64" opacity="0.22"/>
    <circle cx="${size * 0.30}" cy="${size * 0.20}" r="${size * 0.46}" fill="url(#glow)"/>
  </svg>`);

  const otter = await sharp(source)
    .resize({ width: otterSize, height: otterSize, fit: "contain" })
    .png()
    .toBuffer();

  const shadow = Buffer.from(`<svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}" xmlns="http://www.w3.org/2000/svg">
    <ellipse cx="${size / 2}" cy="${size * 0.82}" rx="${size * 0.26}" ry="${size * 0.055}" fill="#113F42" opacity="0.24"/>
  </svg>`);

  const image = await sharp(bg)
    .composite([
      { input: shadow, left: 0, top: 0 },
      { input: otter, left: otterLeft, top: otterTop },
    ])
    .png()
    .toBuffer();

  return sharp(image)
    .composite([{ input: roundedRectSvg(size, radius), blend: "dest-in" }])
    .png()
    .toBuffer();
}

async function run() {
  if (!fs.existsSync(source)) {
    throw new Error(`Missing source icon image: ${source}`);
  }

  const full = await makeIcon(1024);
  fs.writeFileSync(path.join(outDir, "otterpet-icon-1024.png"), full);
  fs.copyFileSync(path.join(outDir, "otterpet-icon-1024.png"), path.join(resourceDir, "OtterPetIcon.png"));

  for (const [name, size] of sizes) {
    const icon = await makeIcon(size);
    fs.writeFileSync(path.join(iconsetDir, name), icon);
  }

  console.log(path.join(outDir, "otterpet-icon-1024.png"));
  console.log(iconsetDir);
}

run().catch((error) => {
  console.error(error);
  process.exit(1);
});
