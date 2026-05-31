# OtterPet v0.1.0

OtterPet is a macOS floating desktop otter that helps with files, code projects, music, and Yeelight Pro room lights.

## Download

Download `OtterPet-0.1.0-macOS.zip` from the GitHub release, unzip it, then open `OtterPet.app`.

If macOS warns that the app is from an unidentified developer, right-click `OtterPet.app`, choose **Open**, then confirm once. This build is ad-hoc signed for easy local sharing, not notarized yet.

## Highlights

- Floating always-on-top Noto-style otter.
- Drag documents onto the otter to extract text and summarize them.
- Drag folders, apps, projects, source files, or archives to open them in VS Code and get a quick project structure summary.
- Supports PDF, DOC/DOCX, RTF/RTFD, ODT, HTML, TXT, Markdown, CSV/TSV, JSON/XML/YAML, common code files, and metadata fallback for unknown files.
- Music controls for Apple Music, NetEase Cloud Music, and system media keys.
- Yeelight Pro room controls for reading rooms, all-house on/off, and named-room on/off.
- New macOS app icon generated from the Noto Emoji otter style.

## Quick Commands

- `读取房间信息`
- `全屋全关`
- `打开小书房灯`
- `网易云播放 晴天`
- `下一首`
- `暂停音乐`

## Known Limitations

- The downloadable app is built for macOS 15 or later.
- OpenAI chat mode needs an API key saved in Settings or provided through `OPENAI_API_KEY`.
- NetEase media-key control may require Accessibility permission.
- Yeelight Pro depends on a configured local `yeelight-ai` environment.
- The app is not notarized yet, so first launch may require right-click Open.

