# TabStage

English · [简体中文](README.zh-CN.md)

[![CI](https://github.com/LongQIByte/TabStage/actions/workflows/ci.yml/badge.svg)](https://github.com/LongQIByte/TabStage/actions/workflows/ci.yml)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-167D76)
[![License MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

**Read guitar tabs and sheet music across all your displays.** Put pages 1 and 2 on a landscape monitor and page 3 on a portrait monitor. Press **Return** and play the whole three-page piece without turning a page. For longer scores, one keystroke advances every display together.

![TabStage library showing two pages on a landscape monitor, one on a portrait monitor and the laptop display excluded](docs/images/library.png)

- **Preview the layout.** The map follows your macOS display arrangement. Click any screen to change its page count.
- **Bring your own scores.** Drop a PDF, images or a folder. Reorder pages, rotate scans and paste additional pages into one score.
- **Read at a distance.** Trim white margins, switch between white, warm and inverted paper, and use a keyboard or page-turn pedal. TabStage asks macOS to keep the displays awake while you play.

## Try it on your Mac

The app targets macOS 14 or later. Build with a Swift 6 toolchain that includes Swift Testing, using Xcode 16 or later or the corresponding Command Line Tools. TabStage uses SwiftUI, AppKit and PDFKit with no third-party package dependencies. The current interface is in Simplified Chinese.

```sh
git clone https://github.com/LongQIByte/TabStage.git
cd TabStage
./scripts/build_app.sh
open /Applications/TabStage.app
```

The script builds in release mode, bundles the icon and demo, signs the app locally with an ad-hoc signature, verifies it and installs it in `/Applications`. You need write access to that directory. The script leaves the library untouched.

1. On a fresh library, **Sunset Arpeggio** is already selected. Press **Return** or double-click the title to start. **Esc** brings you back.
2. Click a display on the map to choose **Auto** (自动), **Off** (停用) or **1–3 pages**. Enable **包含 MacBook 内置屏** to include the laptop panel.
3. Press **⌘O** to import your own music. Turn off **放入自动进入看谱模式** to review the pages before entering full screen.

### The same score on two displays

<p>
  <a href="docs/images/landscape.png"><img src="docs/images/landscape.png" width="68%" alt="Landscape view of Sunset Arpeggio, pages 1 and 2"></a>
  <a href="docs/images/portrait.png"><img src="docs/images/portrait.png" width="29%" alt="Portrait view of Sunset Arpeggio, page 3"></a>
</p>

The two screenshots show the actual reading views, rendered offscreen with the [original three-page demo](Samples/README.md). Click either image for full resolution.

## How pages are assigned

A **spread** is the set of pages visible at once. TabStage fills external displays from left to right. If two left edges line up, the higher display comes first. With no external display, it uses the built-in screen.

| Display shape | Automatic pages |
| --- | ---: |
| Portrait | 1 |
| Landscape or square | 2 |
| Ultrawide, width at least 2.2 times the height | 3 |

For a seven-page score on the two monitors above, the spreads are **1–3**, **4–6** and **7**. A screen with no assigned pages stays blank. **S** moves the first active screen to the end of the reading order. TabStage remembers the order, page counts and built-in display choice for each display combination and orientation. Use **显示选项 → 恢复默认屏幕布局** to reset the current layout.

## Keyboard and pedal controls

| Key | Action |
| --- | --- |
| Return | Start reading the selected score from the library |
| ⌘O | Import a score |
| ⌘V | Paste images or files in the library, press again to append |
| → / ↓ / Space / Page Down | Next spread |
| ← / ↑ / Page Up | Previous spread |
| S / B | Rotate screen order / toggle the built-in display |
| C | Toggle automatic margin trimming, on by default |
| 1 / 2 / 3 | White / warm / inverted paper |
| H | Show or hide controls, also available at the bottom edge |
| Esc / Q / ⌘W | Leave reading mode |
| ⌘Q | Quit TabStage |

Configure a pedal to send one of the next or previous spread keys. The controls hide after about two seconds of inactivity.

## Organize your library

- Import PNG, JPEG, WebP, HEIC, TIFF or unlocked PDF files. One import creates one score. Folders are traversed in natural numeric order, skipping hidden files, packages and symbolic links. PDFs keep their page order.
- Drag thumbnails to reorder them. Use the controls below each thumbnail to rotate it clockwise or remove it. Click a thumbnail to jump to its spread. **添加页面** appends files. **完成粘贴** ends a paste session.
- TabStage copies imports into `~/Library/Application Support/TabStage/`. Rotations, page order and page removals edit the index. Deleting a score from the sidebar moves its library copy to Trash. The original files stay in place.
- The app seeds the demo only when no library index exists. To add it again, import [the demo folder](Samples/Demo-Sunset-Arpeggio-G).

## Development

```sh
swift test
swift build -c release
```

[CI](.github/workflows/ci.yml) runs both commands on macOS. To print the default allocation for seven pages without opening a window, run the installed executable.

```sh
/Applications/TabStage.app/Contents/MacOS/TabStage --diagnose-displays --pages 7
```

The demo PNGs are checked in. To regenerate the score and screenshots, run the following commands in order. The middle step also updates the installed app. The preview renderer uses a temporary library and a simulated three-display arrangement.

```sh
swift scripts/generate_demo_score.swift
./scripts/build_app.sh
./scripts/render_previews.sh
```

## License

TabStage is available under the [MIT License](LICENSE), copyright © 2026 LongQIByte.
The original *Sunset Arpeggio* composition, tablature and score artwork are dedicated to the public domain under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
