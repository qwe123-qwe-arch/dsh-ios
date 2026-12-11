#!/usr/bin/env bash
# 在 macOS 上一条命令生成未签名 ipa
set -euo pipefail
cd "$(dirname "$0")"

IPA_NAME="DSH Pocket V1.0.ipa"
SCHEME="DSHPocket"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "没找到 xcodebuild，请先装 Xcode（App Store 或 https://developer.apple.com/xcode/）"
  exit 1
fi

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "缺少 xcodegen，正在尝试安装：brew install xcodegen"
  if ! command -v brew >/dev/null 2>&1; then
    echo "没有 Homebrew，请先装：https://brew.sh"
    exit 1
  fi
  brew install xcodegen
fi

xcodegen generate

xcodebuild \
  -project DSHPocket.xcodeproj \
  -scheme "$SCHEME" \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

rm -rf Payload
mkdir -p Payload
cp -R "build/Build/Products/Release-iphoneos/DSHPocket.app" Payload/
zip -qry "$IPA_NAME" Payload

echo ""
echo "完成：$(pwd)/$IPA_NAME"
echo "用 Sideloadly / ESign / AltStore 自签安装即可。"
