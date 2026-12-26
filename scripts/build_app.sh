#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product TabStage
bin="$(swift build -c release --show-bin-path)/TabStage"
output="$PWD/.build/package"
bundle="$output/TabStage.app"
contents="$bundle/Contents"
icons="$output/AppIcon.iconset"
dest="/Applications/TabStage.app"
rm -rf "$bundle" "$icons"
mkdir -p "$contents/MacOS" "$contents/Resources/Samples" "$icons"
install -m 755 "$bin" "$contents/MacOS/TabStage"
plutil -lint Resources/Info.plist
install -m 644 Resources/Info.plist "$contents/Info.plist"
sample="Demo-Sunset-Arpeggio-G"
mkdir "$contents/Resources/Samples/$sample"
for page in 01 02 03; do
    install -m 644 "Samples/$sample/$page.png" "$contents/Resources/Samples/$sample/$page.png"
done
swift scripts/Icon.swift "$icons"
iconutil --convert icns "$icons" --output "$contents/Resources/AppIcon.icns"
codesign --force --deep --sign - "$bundle"
codesign --verify --deep --strict "$bundle"

if [[ -e "$dest" ]]; then
    [[ "$(plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist")" == "$(plutil -extract CFBundleIdentifier raw "$contents/Info.plist")" ]] || {
        echo "安装位置已被另一个应用占用" >&2
        exit 1
    }
fi
stage=$(mktemp -d /Applications/.TabStage-install.XXXXXX)
trap 'if [[ -e "$stage/previous.app" && ! -e "$dest" ]]; then mv "$stage/previous.app" "$dest"; fi; rm -rf "$stage"' EXIT
ditto "$bundle" "$stage/TabStage.app"
codesign --verify --deep --strict "$stage/TabStage.app"
if [[ -e "$dest" ]]; then mv "$dest" "$stage/previous.app"; fi
mv "$stage/TabStage.app" "$dest"
codesign --verify --deep --strict --verbose=2 "$dest"
echo "已安装 $dest"
