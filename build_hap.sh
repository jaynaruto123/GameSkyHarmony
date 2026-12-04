#!/usr/bin/env bash
# =============================================================================
# 游民星空鸿蒙版 —— HAP 一键编译脚本
#
# 前置条件：本机需安装 HarmonyOS 工具链（二选一）
#   方式 A：DevEco Studio（自带 hvigor + SDK，图形界面直接 Build 更简单）
#   方式 B：Command Line Tools（命令行工具包，含 hvigorw / ohpm / SDK）
#
# 用法：
#   ./build_hap.sh                      # 自动探测工具链，debug 构建
#   ./build_hap.sh release              # release 构建
#   DEVECO_CLI_CLT_PATH=/path/to/clt ./build_hap.sh   # 手动指定 CLT 路径
# =============================================================================
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

BUILD_MODE="${1:-debug}"
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
info()  { echo -e "${GREEN}[INFO]${NC} $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
err()   { echo -e "${RED}[ERR]${NC} $*" >&2; }

# ---------------------------------------------------------------------------
# 1) 探测 SDK 根目录（其下按 API 版本分目录，如 12/ 或 default/）
# ---------------------------------------------------------------------------
detect_sdk() {
  local candidates=(
    "${OHOS_SDK_HOME:-}"
    "${DEVECO_SDK_HOME:-}"
    "${HARMONY_SDK_HOME:-}"
    "$HOME/DevEco Studio/sdk"
    "/Applications/DevEco-Studio.app/Contents/sdk"
  )
  for p in "${candidates[@]}"; do
    [ -n "$p" ] && [ -d "$p" ] && { echo "$p"; return 0; }
  done
  return 1
}

# ---------------------------------------------------------------------------
# 2) 探测命令行工具链 / devecocli
# ---------------------------------------------------------------------------
detect_clt() {
  local candidates=(
    "${DEVECO_CLI_CLT_PATH:-}"
    "${CLT_DIR:-}"
    "$HOME/command-line-tools"
    "/opt/command-line-tools"
  )
  for p in "${candidates[@]}"; do
    [ -n "$p" ] && [ -d "$p" ] && { echo "$p"; return 0; }
  done
  return 1
}

SDK_DIR="$(detect_sdk || true)"
CLT_DIR="$(detect_clt || true)"

if [ -z "$SDK_DIR" ] && [ -z "$CLT_DIR" ]; then
  err "未找到 HarmonyOS SDK 或 Command Line Tools。"
  err "请安装 DevEco Studio 或命令行工具包后重试，或用环境变量指定路径："
  err "  DEVECO_CLI_CLT_PATH=/你的/命令行工具目录 $0"
  err "  OHOS_SDK_HOME=/你的/SDK目录 $0"
  exit 1
fi

# 若只找到 CLT，SDK 通常内嵌其中
if [ -z "$SDK_DIR" ] && [ -n "$CLT_DIR" ]; then
  for sub in "$CLT_DIR/sdk" "$CLT_DIR/sdk/default/openharmony"; do
    [ -d "$sub" ] && { SDK_DIR="$sub"; break; }
  done
fi

info "SDK 目录: ${SDK_DIR:-未探测到（由工具链自行解析）}"
info "工具链目录: ${CLT_DIR:-未探测到}"

# ---------------------------------------------------------------------------
# 3) 写入 local.properties（hvigor 依赖它定位 SDK）
# ---------------------------------------------------------------------------
if [ -n "$SDK_DIR" ]; then
  printf 'sdk.dir=%s\n' "$SDK_DIR" > "$PROJECT_DIR/local.properties"
  info "已生成 local.properties"
fi

# ---------------------------------------------------------------------------
# 4) 选择构建入口：优先 devecocli，其次 CLT 自带 hvigorw，最后 DevEco 内置 hvigorw
# ---------------------------------------------------------------------------
run_build() {
  local mode="$1"
  if command -v devecocli >/dev/null 2>&1; then
    info "使用 devecocli 构建（mode=$mode）"
    devecocli build --product default --modules entry --build-mode "$mode"
  elif [ -n "$CLT_DIR" ] && [ -f "$CLT_DIR/bin/hvigorw" ]; then
    info "使用 Command Line Tools 的 hvigorw 构建（mode=$mode）"
    export DEVECO_NODE_HOME="${CLT_DIR}/tool/node"
    export PATH="$CLT_DIR/bin:$DEVECO_NODE_HOME/bin:$PATH"
    hvigorw --no-daemon --mode module -p product=default -p module=entry@default assembleHap
  else
    err "未找到可用构建器（devecocli 或 hvigorw）。"
    err "请用 DevEco Studio 打开工程，菜单 Build > Build Hap(s) 直接构建。"
    exit 1
  fi
}

run_build "$BUILD_MODE"

# ---------------------------------------------------------------------------
# 5) 定位并汇报产物
# ---------------------------------------------------------------------------
echo
info "构建结束，查找 HAP 产物："
mapfile -t HAPS < <(find "$PROJECT_DIR/entry/build" -name '*.hap' -type f 2>/dev/null | sort)
if [ ${#HAPS[@]} -eq 0 ]; then
  warn "未发现 HAP 产物，请检查上方构建日志中的报错。"
  exit 1
fi
for h in "${HAPS[@]}"; do
  info "  $(du -h "$h" | cut -f1)  $h"
done
info "签名版（可直接安装到设备）通常位于："
info "  entry/build/default/outputs/default/entry-default-signed.hap"
