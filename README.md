# OtterPet

OtterPet is a macOS floating desktop otter that eats documents, opens code projects in VS Code, controls music, and can talk to Yeelight Pro room lights.

The visual style is based on the Google Noto Emoji otter, with app-specific animation strips and a macOS app icon generated for this project.

![OtterPet icon](assets/app/icon/otterpet-icon-1024.png)

## Download

Download the latest `OtterPet-*-macOS.zip` from GitHub Releases, unzip it, then open `OtterPet.app`.

If macOS says the app is from an unidentified developer, right-click `OtterPet.app`, choose **Open**, then confirm once. The current build is ad-hoc signed for easy sharing, not notarized yet.

## What It Does

- Floats above the desktop as a transparent Noto-style otter.
- Lets you drag documents, source files, folders, apps, and archives onto the otter.
- Shows an eating animation while extracting document text.
- Summarizes local documents and asks what you want to do next.
- Opens code projects and source files in VS Code, then gives a short project structure summary.
- Reads PDF, DOC/DOCX, RTF/RTFD, ODT, HTML, TXT, Markdown, CSV/TSV, JSON/XML/YAML, common code files, and metadata fallback for unknown files.
- Controls Apple Music, NetEase Cloud Music, and system media keys from chat commands.
- Supports Yeelight Pro commands for reading rooms, all-house on/off, and named-room on/off.
- Can use OpenAI chat/task mode when you add an API key in Settings or launch with `OPENAI_API_KEY`.

## Quick Commands

Try these in the chat panel:

```text
读取房间信息
全屋全关
打开小书房灯
网易云播放 晴天
下一首
暂停音乐
诊断网易云
```

## Requirements

- macOS 15 or later.
- For source builds: Swift 6 / Xcode Command Line Tools.
- For VS Code workflow: `/Users/<you>/bin/code` or `/Applications/Visual Studio Code.app`.
- For NetEase media-key control: Accessibility permission may be required.
- For Yeelight Pro: a configured local `yeelight-ai` environment.
- For OpenAI chat mode: an API key saved in Settings or provided through `OPENAI_API_KEY`.

## Build From Source

```bash
swift build
bash tools/build_app_bundle.sh
open build/OtterPet.app
```

Create a distributable zip:

```bash
bash tools/package_release.sh 0.1.0
```

The zip and checksum are written to `dist/`.

## Verify

```bash
swift build
bash tools/build_app_bundle.sh
bash tools/verify_document_flow.sh
bash tools/verify_music_intents.sh
bash tools/verify_light_intents.sh
```

If you have the bundled Codex Node runtime with `sharp`, you can also verify generated assets:

```bash
NODE_PATH=/Users/jeff.jiang/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules \
  /Users/jeff.jiang/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/bin/node \
  tools/verify_assets.js
```

## Permissions

- Notifications: requested when document tasks finish.
- Apple Music automation: macOS may ask the first time OtterPet controls Music.
- NetEase/system media keys: require Accessibility permission for real media-key events.
- VS Code: project drops prefer `${HOME}/bin/code --reuse-window`, then fall back to `/Applications/Visual Studio Code.app`.
- Yeelight Pro: real light changes run only after explicit all-house or named-room commands.

## Visual Assets And Licenses

The otter body is derived from Google Noto Emoji:

- Source: <https://github.com/googlefonts/noto-emoji/blob/main/svg/emoji_u1f9a6.svg>
- License: SIL Open Font License 1.1
- Local reference: `assets/references/github/noto-emoji/otter.svg`

Additional reference assets from Twemoji and OpenMoji are stored under `assets/references/github/` with their licenses for traceability, but the selected app style is Noto Emoji.

See [NOTICE.md](NOTICE.md) for third-party asset notes.

## Release Notes

See [docs/RELEASE_NOTES_v0.1.0.md](docs/RELEASE_NOTES_v0.1.0.md).

## Promotion

See [docs/MARKETING_PLAN.md](docs/MARKETING_PLAN.md).

