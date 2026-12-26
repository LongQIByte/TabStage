# TabStage · 吉他谱多屏展台

[English](README.md) · 简体中文

[![CI](https://github.com/LongQIByte/TabStage/actions/workflows/ci.yml/badge.svg)](https://github.com/LongQIByte/TabStage/actions/workflows/ci.yml)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-167D76)
[![MIT 许可](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

**把吉他谱和乐谱平铺到多块屏幕上。** 横屏显示第 1、2 页，竖屏显示第 3 页。按下 **回车**，三页曲谱从头弹到尾都不用翻页。遇到更长的曲子，按一次方向键，所有屏幕一起换到下一组。

![TabStage 曲谱库中的三屏布局，横屏放两页，竖屏放一页，笔记本内置屏已排除](docs/images/library.png)

- **先看布局再上屏。** 预览图跟随 macOS 的屏幕排列，点击任意屏幕就能调整显示页数。
- **直接整理手里的谱。** 拖入 PDF、图片或文件夹，拖动缩略图调整页序，旋转扫描件，连续粘贴多张图片组成一首曲谱。
- **坐在琴前也能看清。** 自动裁剪白边，切换白纸、暖纸和暗夜反色，支持键盘和翻页踏板。看谱期间应用会请求 macOS 保持屏幕常亮。

## 安装与试用

应用最低支持 macOS 14。构建需要包含 Swift Testing 的 Swift 6 工具链，可使用 Xcode 16 或更高版本，或相应的 Command Line Tools。应用采用 SwiftUI、AppKit 和 PDFKit，无第三方包依赖，当前界面为简体中文。

```sh
git clone https://github.com/LongQIByte/TabStage.git
cd TabStage
./scripts/build_app.sh
open /Applications/TabStage.app
```

构建脚本会编译 Release 版本，打包图标和演示谱，进行本地 ad-hoc 签名并校验，然后安装到 `/Applications`。安装需要该目录的写入权限，脚本不会修改曲谱库。

1. 新曲谱库会自动选中 **Sunset Arpeggio**。按 **回车** 或双击曲名开始看谱，按 **Esc** 返回。
2. 点击布局图中的屏幕，选择「自动」「停用」或指定 1–3 页。开启「包含 MacBook 内置屏」可让笔记本屏幕一起显示曲谱。
3. 按 **⌘O** 导入自己的曲谱。想先整理页面，可以关闭「放入自动进入看谱模式」。

### 同一首曲谱在两块屏幕上的效果

<p>
  <a href="docs/images/landscape.png"><img src="docs/images/landscape.png" width="68%" alt="横屏显示 Sunset Arpeggio 第 1、2 页"></a>
  <a href="docs/images/portrait.png"><img src="docs/images/portrait.png" width="29%" alt="竖屏显示 Sunset Arpeggio 第 3 页"></a>
</p>

两张图均由实际看谱界面离屏渲染，使用随应用附带的[三页原创演示谱](Samples/README.md)。点击图片可以查看原始分辨率。

## 多屏如何分页

**一组**指所有屏幕同时显示的页面。连接外接屏时，默认只使用外接屏，按屏幕左边缘从左到右排列。左边缘对齐时，上方屏幕优先。没有外接屏时，自动使用内置屏。

| 屏幕形状 | 自动分配页数 |
| --- | ---: |
| 竖屏 | 1 |
| 普通横屏或方屏 | 2 |
| 宽高比达到 2.2 的超宽屏 | 3 |

上图的两块外接屏放一首七页曲谱，会依次显示 **1–3 页、4–6 页、第 7 页**。最后一组没分到页面的屏幕会留空。按 **S** 将首屏移到队尾，两块屏幕时就是对调。应用会按显示器组合和方向记住顺序、页数及内置屏选择。使用「显示选项 → 恢复默认屏幕布局」可重置当前组合。

## 键盘与踏板

| 按键 | 操作 |
| --- | --- |
| 回车 | 从曲谱库进入看谱模式 |
| ⌘O | 导入曲谱 |
| ⌘V | 在曲谱库粘贴图片或文件，再次按下可追加 |
| → / ↓ / 空格 / Page Down | 下一组 |
| ← / ↑ / Page Up | 上一组 |
| S / B | 交换屏幕顺序 / 切换内置屏 |
| C | 切换智能白边裁剪，默认开启 |
| 1 / 2 / 3 | 纯白原谱 / 护眼暖纸 / 暗夜反色 |
| H | 显示或隐藏控制条，也可以把鼠标移到屏幕底部唤出 |
| Esc / Q / ⌘W | 退出看谱模式，返回曲谱库 |
| ⌘Q | 退出 TabStage |

将翻页踏板设置为发送上一组或下一组对应的按键即可。控制条在静止约两秒后自动隐藏。

## 整理曲谱库

- 支持 PNG、JPEG、WebP、HEIC、TIFF 图片和未加密的 PDF。一次导入生成一首曲谱。文件夹按自然数字顺序递归读取，跳过隐藏文件、软件包和符号链接。多页 PDF 保留原页序。
- 拖动缩略图调整顺序，点击缩略图跳到对应组。页下方按钮可顺时针旋转或移除单页。「添加页面」会追加文件，「完成粘贴」结束本次合并。
- 文件副本保存在 `~/Library/Application Support/TabStage/`。调整页序、旋转和移除单页只改索引。在侧栏删除整首曲谱时，应用会把该曲的库内副本移到废纸篓，原始文件保留。
- 应用仅在没有曲谱库索引时预置演示谱。需要重新添加时，导入[演示谱文件夹](Samples/Demo-Sunset-Arpeggio-G)即可。

## 构建、测试与诊断

```sh
swift test
swift build -c release
```

[持续集成](.github/workflows/ci.yml) 会在 macOS 上执行上述两条命令。下列命令打印当前显示器的默认七页分配方案，不会打开窗口。

```sh
/Applications/TabStage.app/Contents/MacOS/TabStage --diagnose-displays --pages 7
```

仓库已包含三页 PNG。要重新生成曲谱和预览图，依次运行以下命令。第二步也会更新已安装的应用。预览脚本使用独立临时曲谱库和模拟三屏布局，离屏渲染真实界面。

```sh
swift scripts/generate_demo_score.swift
./scripts/build_app.sh
./scripts/render_previews.sh
```

## 许可

TabStage 依照 [MIT 许可证](LICENSE) 开源，版权归 LongQIByte 所有，2026 年。
原创演示曲《Sunset Arpeggio》的音乐、六线谱与谱面设计采用 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) 贡献至公有领域。
