const fs = require("fs");
const path = require("path");
const sharp = require("sharp");

const root = process.cwd();
const previewDir = path.join(root, "assets/previews");
const appAssetDir = path.join(root, "assets/app");
const resourceDir = path.join(root, "Sources/OtterPet/Resources");
const notoSvg = path.join(root, "assets/references/github/noto-emoji/otter.svg");

fs.mkdirSync(previewDir, { recursive: true });
fs.mkdirSync(appAssetDir, { recursive: true });
fs.mkdirSync(resourceDir, { recursive: true });

function dataUri(file) {
  const svg = fs.readFileSync(file, "utf8");
  return `data:image/svg+xml;base64,${Buffer.from(svg).toString("base64")}`;
}

const sourceUri = dataUri(notoSvg);
const previewSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="980" viewBox="0 0 1600 980">
  <style>
    .bg { fill: #F7FAF8; }
    .card { fill: #FFFFFF; stroke: #D8E2DF; stroke-width: 2; }
    .title { font: 760 50px -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; fill: #17252B; }
    .subtitle { font: 400 24px -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; fill: #60737B; }
    .h { font: 720 27px -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; fill: #203039; }
    .body { font: 400 19px -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; fill: #60737B; }
    .mono { font: 500 16px ui-monospace, SFMono-Regular, Menlo, monospace; fill: #60737B; }
    .tag { font: 700 17px -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; fill: #FFFFFF; }
  </style>
  <rect class="bg" width="1600" height="980"/>
  <text x="72" y="90" class="title">海獭 Pet 视觉方向：Noto Emoji</text>
  <text x="72" y="132" class="subtitle">已按你的反馈锁定 Noto Emoji 这种质感。下面只展示 Noto 原始参考和桌面 pet 使用尺寸。</text>

  <g transform="translate(72,190)">
    <rect class="card" width="690" height="660" rx="22"/>
    <text x="34" y="58" class="h">原始 GitHub 参考</text>
    <rect x="70" y="100" width="550" height="390" rx="36" fill="#EEF5F2"/>
    <image href="${sourceUri}" x="165" y="130" width="360" height="330" preserveAspectRatio="xMidYMid meet"/>
    <text x="34" y="548" class="body">Source: Google Noto Emoji / emoji_u1f9a6.svg</text>
    <text x="34" y="584" class="body">License: SIL Open Font License 1.1</text>
    <text x="34" y="620" class="mono">github.com/googlefonts/noto-emoji</text>
  </g>

  <g transform="translate(838,190)">
    <rect class="card" width="690" height="660" rx="22"/>
    <text x="34" y="58" class="h">桌面 Pet 使用预览</text>
    <rect x="52" y="96" width="250" height="250" rx="42" fill="#EEF5F2"/>
    <image href="${sourceUri}" x="86" y="126" width="182" height="180" preserveAspectRatio="xMidYMid meet"/>
    <rect x="370" y="96" width="150" height="150" rx="30" fill="#EEF5F2"/>
    <image href="${sourceUri}" x="392" y="112" width="106" height="110" preserveAspectRatio="xMidYMid meet"/>
    <rect x="552" y="96" width="76" height="76" rx="18" fill="#EEF5F2"/>
    <image href="${sourceUri}" x="561" y="104" width="58" height="58" preserveAspectRatio="xMidYMid meet"/>

    <rect x="52" y="392" width="118" height="36" rx="18" fill="#287D71"/>
    <text x="111" y="416" text-anchor="middle" class="tag">确认风格</text>
    <text x="52" y="472" class="body">后续动画要求：</text>
    <text x="52" y="508" class="body">1. 保持 Noto 的褐色渐变、面部比例、爪子和尾巴特征。</text>
    <text x="52" y="544" class="body">2. 不做粗糙手绘替代，不换成表情包或玩偶风。</text>
    <text x="52" y="580" class="body">3. 生成 9 状态 spritesheet 前先用这张作为 canonical reference。</text>
    <text x="52" y="616" class="body">4. App 当前先使用静态 Noto PNG，占位等待完整动画。</text>
  </g>

  <text x="72" y="920" class="body">输出文件：assets/app/otter-noto.png、Sources/OtterPet/Resources/otter-noto.png。确认后进入 Noto 风格 9 状态动画。</text>
</svg>`;

const previewSvgPath = path.join(previewDir, "otter-noto-confirmation.svg");
const previewPngPath = path.join(previewDir, "otter-noto-confirmation.png");
const appPngPath = path.join(appAssetDir, "otter-noto.png");
const resourcePngPath = path.join(resourceDir, "otter-noto.png");

fs.writeFileSync(previewSvgPath, previewSvg);

async function run() {
  await sharp(Buffer.from(previewSvg)).png().toFile(previewPngPath);
  await sharp(notoSvg).resize({ width: 512, height: 512, fit: "contain" }).png().toFile(appPngPath);
  fs.copyFileSync(appPngPath, resourcePngPath);
  console.log(previewSvgPath);
  console.log(previewPngPath);
  console.log(appPngPath);
  console.log(resourcePngPath);
}

run().catch((error) => {
  console.error(error);
  process.exit(1);
});

