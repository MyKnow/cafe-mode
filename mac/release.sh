#!/bin/zsh
# 나눠 줄 맥 설치 파일(CafeMode-버전.dmg)을 만든다. 사용법: ./release.sh [만들 폴더]
# Developer ID 인증서와, 애플 확인을 받을 계정이 있어야 한다. 계정은 한 번만 저장해 둔다:
#   xcrun notarytool store-credentials cafe-mode
# NOTARY=skip을 붙이면 애플에 보내지 않고 만들어만 본다. 그렇게 만든 것은 나눠 주지 않는다.
set -e
here="${0:A:h}"
out="${1:-${here:h}}"
version="$(plutil -extract CFBundleShortVersionString raw "$here/Info.plist")"
dmg="$out/CafeMode-$version.dmg"
box="$(mktemp -d)"
trap 'rm -rf "$box"' EXIT

ARCHS="arm64 x86_64" SIGN="${SIGN:-Developer ID Application}" "$here/build.sh" "$box"
codesign --verify --strict --deep "$box/CafeMode.app"

# 열면 앱과 응용 프로그램 폴더가 나란히 보여서 끌어다 놓으면 된다.
ln -s /Applications "$box/Applications"
hdiutil create -quiet -ov -volname "카페 모드" -srcfolder "$box" -format UDZO "$dmg"
codesign --sign "${SIGN:-Developer ID Application}" --timestamp "$dmg"

if [[ "$NOTARY" != skip ]]; then
  xcrun notarytool submit "$dmg" --keychain-profile "${NOTARY:-cafe-mode}" --wait
  xcrun stapler staple "$dmg"
  spctl --assess --type open --context context:primary-signature --verbose "$dmg"
fi
echo "만들었습니다: $dmg"
