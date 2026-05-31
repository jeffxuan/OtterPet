const fs = require("fs");
const path = require("path");
const sharp = require("sharp");

const root = process.cwd();
const notoSvg = path.join(root, "assets/references/github/noto-emoji/otter.svg");
const packageDir = path.join(root, "pets/noto-otter");
const qaDir = path.join(packageDir, "qa");
fs.mkdirSync(packageDir, { recursive: true });
fs.mkdirSync(qaDir, { recursive: true });

function dataUri(file) {
  const svg = fs.readFileSync(file, "utf8");
  return `data:image/svg+xml;base64,${Buffer.from(svg).toString("base64")}`;
}

const otterUri = dataUri(notoSvg);
const states = [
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
const frameCount = 6;
const cellWidth = 192;
const cellHeight = 208;
const atlasWidth = cellWidth * frameCount;
const atlasHeight = cellHeight * states.length;

function otterTransform(state, frame) {
  const t = frame / (frameCount - 1);
  const wave = Math.sin(t * Math.PI * 2);
  switch (state) {
    case "running-right":
      return `translate(${22 + t * 18} ${26 + Math.abs(wave) * 4}) rotate(${wave * 3} 78 78)`;
    case "running-left":
      return `translate(${14 - t * 18 + 156} ${26 + Math.abs(wave) * 4}) scale(-1 1) rotate(${wave * 3} 78 78)`;
    case "waving":
      return `translate(18 25) rotate(${wave * 5} 78 78)`;
    case "jumping":
      return `translate(18 ${30 - Math.sin(t * Math.PI) * 38}) rotate(${wave * 3} 78 78)`;
    case "failed":
      return `translate(${18 + (frame % 2 === 0 ? -3 : 3)} 27) rotate(${frame % 2 === 0 ? -4 : 4} 78 78)`;
    case "waiting":
      return `translate(${18 + wave * 3} 25) rotate(${-2 + t * 4} 78 78)`;
    case "running":
      return `translate(18 25) rotate(${frame % 2 === 0 ? -2 : 2} 78 78)`;
    case "review":
      return `translate(18 25) rotate(${-4 + Math.sin(t * Math.PI) * 5} 78 78)`;
    case "idle":
    default:
      return `translate(18 ${26 + wave * 2}) rotate(${wave * 1.2} 78 78)`;
  }
}

function accent(state, frame) {
  const t = frame / (frameCount - 1);
  switch (state) {
    case "idle":
      return frame === 2 ? `<ellipse cx="79" cy="68" rx="9" ry="2.8" fill="#27282D" opacity="0.88"/>` : "";
    case "waving":
      return `<path d="M122 ${70 - Math.sin(t * Math.PI) * 8} q18 -18 30 0" fill="none" stroke="#8A5D4D" stroke-width="10" stroke-linecap="round" opacity="0.95"/>`;
    case "failed":
      return `<path d="M127 41 l22 22 M149 41 l-22 22" stroke="#E15B4F" stroke-width="8" stroke-linecap="round" opacity="${frame % 2 === 0 ? 0.95 : 0.55}"/>`;
    case "waiting":
      return `<circle cx="${132 + frame * 3}" cy="${43 - (frame % 2) * 5}" r="${5 + (frame % 2)}" fill="#287D71" opacity="0.9"/>`;
    case "running":
      return [0, 1, 2].map((d) => {
        const active = d === frame % 3 ? 1 : 0.38;
        return `<circle cx="${124 + d * 15}" cy="${44 - d * 6}" r="5" fill="#287D71" opacity="${active}"/>`;
      }).join("");
    case "review":
      return `<rect x="121" y="45" width="42" height="52" rx="8" fill="#FFFFFF" stroke="#B9C9CB" stroke-width="2" opacity="0.95"/>
        <rect x="130" y="62" width="23" height="3" rx="1.5" fill="#82979B"/>
        <rect x="130" y="72" width="18" height="3" rx="1.5" fill="#A9B9BC"/>`;
    default:
      return "";
  }
}

function frameSvg(state, frame) {
  const transform = otterTransform(state, frame);
  return `<g>
    <g transform="${transform}">
      <image href="${otterUri}" x="0" y="0" width="156" height="156" preserveAspectRatio="xMidYMid meet"/>
    </g>
    ${accent(state, frame)}
  </g>`;
}

function atlasSvg() {
  let svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${atlasWidth}" height="${atlasHeight}" viewBox="0 0 ${atlasWidth} ${atlasHeight}">`;
  states.forEach((state, row) => {
    for (let frame = 0; frame < frameCount; frame += 1) {
      svg += `<g transform="translate(${frame * cellWidth} ${row * cellHeight})">${frameSvg(state, frame)}</g>`;
    }
  });
  svg += "</svg>";
  return svg;
}

function contactSheetSvg() {
  const labelWidth = 150;
  let svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${atlasWidth + labelWidth}" height="${atlasHeight}" viewBox="0 0 ${atlasWidth + labelWidth} ${atlasHeight}">
    <rect width="100%" height="100%" fill="#F7FAF8"/>
    <style>.label{font:700 18px -apple-system,BlinkMacSystemFont,'PingFang SC',sans-serif;fill:#203039}</style>`;
  states.forEach((state, row) => {
    svg += `<text class="label" x="18" y="${row * cellHeight + 110}">${state}</text>`;
    for (let frame = 0; frame < frameCount; frame += 1) {
      svg += `<rect x="${labelWidth + frame * cellWidth}" y="${row * cellHeight}" width="${cellWidth}" height="${cellHeight}" fill="${frame % 2 ? "#EEF5F2" : "#FFFFFF"}"/>
        <g transform="translate(${labelWidth + frame * cellWidth} ${row * cellHeight})">${frameSvg(state, frame)}</g>`;
    }
  });
  svg += "</svg>";
  return svg;
}

async function run() {
  const atlas = atlasSvg();
  const contact = contactSheetSvg();
  const pngPath = path.join(packageDir, "spritesheet.png");
  const webpPath = path.join(packageDir, "spritesheet.webp");
  const contactPath = path.join(qaDir, "contact-sheet.png");
  await sharp(Buffer.from(atlas)).png().toFile(pngPath);
  await sharp(Buffer.from(atlas)).webp({ quality: 95 }).toFile(webpPath);
  await sharp(Buffer.from(contact)).png().toFile(contactPath);

  const pet = {
    id: "noto-otter",
    displayName: "Noto Otter",
    description: "A Noto Emoji style otter desktop pet with document-eating companion behavior.",
    spritesheetPath: "spritesheet.webp",
    frameWidth: cellWidth,
    frameHeight: cellHeight,
    frameCount,
    states,
    source: {
      name: "Google Noto Emoji otter",
      url: "https://github.com/googlefonts/noto-emoji/blob/main/svg/emoji_u1f9a6.svg",
      license: "SIL Open Font License 1.1",
    },
  };
  fs.writeFileSync(path.join(packageDir, "pet.json"), JSON.stringify(pet, null, 2));
  console.log(pngPath);
  console.log(webpPath);
  console.log(contactPath);
}

run().catch((error) => {
  console.error(error);
  process.exit(1);
});

