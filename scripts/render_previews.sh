#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

resources=".build/package/TabStage.app/Contents/Resources"
if [[ ! -f "$resources/AppIcon.icns" ]]; then
    echo "Run ./scripts/build_app.sh first to prepare the app resources." >&2
    exit 1
fi

# Compile the views with a different entry point. No app delegate or live windows.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
swiftc -swift-version 6 -emit-module -emit-library -static -module-name TabStageCore \
    Sources/TabStageCore/*.swift -emit-module-path "$work/TabStageCore.swiftmodule" \
    -o "$work/libTabStageCore.a"
views=()
for file in Sources/TabStage/*.swift; do
    if [[ "$file" != */Application.swift ]]; then views+=("$file"); fi
done
swiftc -swift-version 6 -parse-as-library -I "$work" -L "$work" -lTabStageCore \
    "${views[@]}" scripts/RenderPreviews.swift -o "$work/render"
mkdir -p docs/images
"$work/render" "$resources" "$work" docs/images
