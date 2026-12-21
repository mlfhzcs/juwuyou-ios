#!/bin/bash
# 剧无忧 — Mac 一键编译 IPA（免签名版，产出后用 AltStore/爱思助手签名安装）
set -e

echo "=================================="
echo "  剧无忧 IPA 编译脚本"
echo "=================================="

if [[ "$(uname)" != "Darwin" ]]; then
  echo "❌ 此脚本只能在 macOS + Xcode 上运行"
  exit 1
fi
if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "❌ 未找到 Xcode，请先装 Xcode"
  exit 1
fi
if ! command -v xcodegen >/dev/null 2>&1; then
  echo ">> 安装 xcodegen..."; brew install xcodegen
fi

cd "$(dirname "$0")/VIPVideo"
echo ">> 生成 Xcode 工程..."
xcodegen generate

echo ">> 编译（免签名）..."
rm -rf build
xcodebuild -project VIPVideo.xcodeproj \
  -scheme VIPVideo \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGN_IDENTITY="" \
  build

echo ">> 打包 IPA..."
APP_PATH=$(find build/DerivedData -name "*.app" -type d | head -1)
mkdir -p build/ipa/Payload
cp -R "$APP_PATH" build/ipa/Payload/
cd build/ipa
zip -qry ../剧无忧.ipa Payload
cd ../..

echo "=================================="
echo "✅ 编译完成！IPA 位置:"
echo "   $(pwd)/VIPVideo/build/剧无忧.ipa"
echo ""
echo "安装：用 AltStore / Sideloadly / 爱思助手 签名后安装到 iPhone"
echo "=================================="
