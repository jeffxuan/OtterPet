const fs = require("fs");
const path = require("path");
const sharp = require("sharp");

const root = process.cwd();
const required = [
  ["assets/app/otter-noto.png", 512, 512],
  ["assets/app/otter-eating-strip.png", 1536, 208],
  ["assets/app/otter-idle-strip.png", 1152, 208],
  ["assets/app/otter-waiting-strip.png", 1152, 208],
  ["assets/app/otter-thinking-strip.png", 1152, 208],
  ["assets/app/otter-success-strip.png", 1152, 208],
  ["assets/app/otter-failed-strip.png", 1152, 208],
  ["assets/app/otter-music-strip.png", 1152, 208],
  ["Sources/OtterPet/Resources/otter-eating-strip.png", 1536, 208],
  ["Sources/OtterPet/Resources/otter-idle-strip.png", 1152, 208],
  ["Sources/OtterPet/Resources/otter-waiting-strip.png", 1152, 208],
  ["Sources/OtterPet/Resources/otter-thinking-strip.png", 1152, 208],
  ["Sources/OtterPet/Resources/otter-success-strip.png", 1152, 208],
  ["Sources/OtterPet/Resources/otter-failed-strip.png", 1152, 208],
  ["Sources/OtterPet/Resources/otter-music-strip.png", 1152, 208],
];

async function run() {
  for (const [relative, width, height] of required) {
    const file = path.join(root, relative);
    if (!fs.existsSync(file)) {
      throw new Error(`Missing ${relative}`);
    }
    const meta = await sharp(file).metadata();
    if (meta.width !== width || meta.height !== height) {
      throw new Error(`${relative} expected ${width}x${height}, got ${meta.width}x${meta.height}`);
    }
    console.log(`ok ${relative} ${meta.width}x${meta.height}`);
  }
}

run().catch((error) => {
  console.error(error.message);
  process.exit(1);
});

