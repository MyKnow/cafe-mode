#!/bin/zsh
# CafeMode.app을 만든다. 사용법: ./build.sh [만들 폴더] [debug|release]
# 나눠 줄 앱은 release.sh가 만든다. 그때는 ARCHS(만들 칩)와 SIGN(서명할 인증서)을 넘겨받는다.
set -e
here="${0:A:h}"
out="${1:-${here:h}}"
kind="${2:-release}"
work="${TMPDIR:-/tmp}/cafe-mode-build"

build=(swift build --package-path "$here" --scratch-path "$work" -c "$kind")
for arch in ${=ARCHS}; do build+=(--arch "$arch"); done
$build
binary="$($build --show-bin-path)/CafeMode"

app="$out/CafeMode.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/"
cp "$here/Info.plist" "$app/Contents/"
cp "$here/face.icns" "$app/Contents/Resources/"
cp -R "${here:h}/screen" "$app/Contents/Resources/"
if [[ -n "$SIGN" ]]; then
  codesign --force --sign "$SIGN" --options runtime --timestamp --entitlements "$here/release.entitlements" "$app"
else
  codesign --force --sign - "$app"
fi
echo "만들었습니다: $app"
