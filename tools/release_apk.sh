#!/usr/bin/env bash
# 出包脚本：构建 release APK，且**只**往工作区放一份成品。
# 规矩（2026-12-06 定）：成品在整个机器上只保留一份，位置 = 工作区根目录。
# 绝对不要再复制到 D:\dev —— 那里只是工具链目录，不放 APK。
set -euo pipefail

PROJ="/c/Users/ing/Documents/deepseek-harness/default-workspace/ji_simple_worklog"
WS="/c/Users/ing/Documents/deepseek-harness/default-workspace"

cd "$PROJ"

# 版本号取自 pubspec.yaml 的 version: x.y.z+build
VER=$(grep -m1 '^version:' pubspec.yaml | sed -E 's/^version:[[:space:]]*//; s/\+.*$//' | tr -d '\r')
[ -n "$VER" ] || { echo "无法从 pubspec.yaml 读取 version"; exit 1; }
OUT="$WS/极简记工时-${VER}.apk"

echo "[$(date +%H:%M:%S)] building release $VER ..."
flutter build apk --release

SRC="build/app/outputs/flutter-apk/app-release.apk"
[ -f "$SRC" ] || { echo "构建产物不存在: $SRC"; exit 1; }

cp -f "$SRC" "$OUT"
echo "[$(date +%H:%M:%S)] 成品(唯一一份): $OUT  $(stat -c %s "$OUT") bytes  md5=$(md5sum "$OUT" | cut -d' ' -f1)"

# 防呆：如果 D:\dev 里又冒出同版本，直接删掉并告警
DUP="/d/dev/极简记工时-${VER}.apk"
if [ -f "$DUP" ]; then
  rm -f "$DUP"
  echo "[warn] 发现 D 盘重复副本并已删除: $DUP（规则：成品只放工作区）"
fi