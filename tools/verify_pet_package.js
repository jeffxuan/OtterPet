const fs = require("fs");
const path = require("path");
const sharp = require("sharp");

const root = process.cwd();
const petDir = path.join(root, "pets/noto-otter");
const expectedStates = [
  "idle",
  "running-right",
  "running-left",
  "waving",
  "jumping",
  "failed",
  "waiting",
  "running",
  "review",
];

async function assertImage(relative, width, height) {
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

async function run() {
  await assertImage("pets/noto-otter/spritesheet.png", 1152, 1872);
  await assertImage("pets/noto-otter/spritesheet.webp", 1152, 1872);
  await assertImage("pets/noto-otter/qa/contact-sheet.png", 1302, 1872);

  const petJsonPath = path.join(petDir, "pet.json");
  const pet = JSON.parse(fs.readFileSync(petJsonPath, "utf8"));
  if (pet.id !== "noto-otter") throw new Error("pet id mismatch");
  if (pet.spritesheetPath !== "spritesheet.webp") throw new Error("spritesheetPath mismatch");
  if (pet.frameWidth !== 192 || pet.frameHeight !== 208 || pet.frameCount !== 6) {
    throw new Error("frame metadata mismatch");
  }
  if (JSON.stringify(pet.states) !== JSON.stringify(expectedStates)) {
    throw new Error("state list mismatch");
  }
  console.log("ok pets/noto-otter/pet.json");
}

run().catch((error) => {
  console.error(error.message);
  process.exit(1);
});

