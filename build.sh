#!/bin/bash
set -e
cd "$(dirname "$0")"

echo "==> 检查 xcodegen"
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "未安装 xcodegen，请先执行：brew install xcodegen"
  exit 1
fi

echo "==> 生成 Xcode 工程"
xcodegen generate

echo "==> 打开工程"
open VIPVideo.xcodeproj

echo "完成：在 Xcode 里选模拟器或真机，按 Cmd+R 运行。"
echo "第一次运行前请在 App 的「源管理」里添加你的采集站 API。"

