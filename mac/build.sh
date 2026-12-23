#!/bin/zsh
# CafeMode.app을 만든다. 사용법: ./build.sh [만들 폴더] [debug|release]
set -e
here="${0:A:h}"
out="${1:-${here:h}}"
kind="${2:-release}"
work="${TMPDIR:-/tmp}/cafe-mode-build"

swift build --package-path "$here" --scratch-path "$work" -c "$kind"
binary="$(swift build --package-path "$here" --scratch-path "$work" -c "$kind" --show-bin-path)/CafeMode"

app="$out/CafeMode.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/"
cp "$here/Info.plist" "$app/Contents/"
cp -R "${here:h}/screen" "$app/Contents/Resources/"
codesign --force --sign - "$app"
echo "만들었습니다: $app"
