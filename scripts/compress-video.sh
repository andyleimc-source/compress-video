#!/usr/bin/env bash
# compress-video.sh — 跨平台视频压缩(H.265/HEVC),自动检测并安装 FFmpeg。
# 思路:多数视频码率虚高,用 H.265 + CRF 重编码即可在肉眼几乎无损的前提下大幅缩体积。
#
# 用法:
#   ./compress-video.sh <输入文件> [CRF值] [输出文件]
#   CRF 默认 28(越小越清晰越大;录屏/带文字内容想更清晰可用 23~25)。
#
# 例:
#   ./compress-video.sh demo.mp4
#   ./compress-video.sh demo.mp4 24
#   ./compress-video.sh demo.mp4 28 out.mp4
#
set -euo pipefail

# ---------- 颜色输出 ----------
if [ -t 1 ]; then
  C_BLUE=$'\033[1;34m'; C_GRN=$'\033[1;32m'; C_YEL=$'\033[1;33m'; C_RED=$'\033[1;31m'; C_DIM=$'\033[2m'; C_RST=$'\033[0m'
else
  C_BLUE=""; C_GRN=""; C_YEL=""; C_RED=""; C_DIM=""; C_RST=""
fi
info()  { printf "%s\n" "${C_BLUE}▸${C_RST} $*"; }
ok()    { printf "%s\n" "${C_GRN}✓${C_RST} $*"; }
warn()  { printf "%s\n" "${C_YEL}!${C_RST} $*"; }
err()   { printf "%s\n" "${C_RED}✗${C_RST} $*" >&2; }

# ---------- 参数 ----------
if [ $# -lt 1 ]; then
  err "缺少输入文件。用法: $0 <输入文件> [CRF默认28] [输出文件]"
  exit 1
fi
INPUT="$1"
CRF="${2:-28}"
OUTPUT="${3:-}"

if [ ! -f "$INPUT" ]; then
  err "找不到文件: $INPUT"
  exit 1
fi

# ---------- 依赖检测 + 自动安装 FFmpeg ----------
install_ffmpeg() {
  local os; os="$(uname -s)"
  warn "未检测到 FFmpeg,尝试自动安装…"
  case "$os" in
    Darwin)
      if command -v brew >/dev/null 2>&1; then
        info "用 Homebrew 安装: brew install ffmpeg"
        brew install ffmpeg
      else
        err "未装 Homebrew。请先装 Homebrew (https://brew.sh) 后重试,或手动安装 FFmpeg。"
        exit 1
      fi
      ;;
    Linux)
      if   command -v apt-get >/dev/null 2>&1; then info "apt 安装 ffmpeg(需要 sudo)"; sudo apt-get update && sudo apt-get install -y ffmpeg
      elif command -v dnf     >/dev/null 2>&1; then info "dnf 安装 ffmpeg(需要 sudo)"; sudo dnf install -y ffmpeg
      elif command -v pacman  >/dev/null 2>&1; then info "pacman 安装 ffmpeg(需要 sudo)"; sudo pacman -S --noconfirm ffmpeg
      elif command -v zypper  >/dev/null 2>&1; then info "zypper 安装 ffmpeg(需要 sudo)"; sudo zypper install -y ffmpeg
      elif command -v apk     >/dev/null 2>&1; then info "apk 安装 ffmpeg(需要 sudo)"; sudo apk add ffmpeg
      else
        err "未识别的 Linux 包管理器。请手动安装 ffmpeg 后重试。"
        exit 1
      fi
      ;;
    MINGW*|MSYS*|CYGWIN*)
      if   command -v winget >/dev/null 2>&1; then info "winget 安装 ffmpeg"; winget install -e --id Gyan.FFmpeg
      elif command -v choco  >/dev/null 2>&1; then info "choco 安装 ffmpeg"; choco install -y ffmpeg
      elif command -v scoop  >/dev/null 2>&1; then info "scoop 安装 ffmpeg"; scoop install ffmpeg
      else
        err "Windows 未检测到 winget/choco/scoop。请装其一后重试,或从 https://ffmpeg.org/download.html 手动安装。"
        exit 1
      fi
      ;;
    *)
      err "未知系统 ($os)。请手动安装 FFmpeg: https://ffmpeg.org/download.html"
      exit 1
      ;;
  esac
}

if ! command -v ffmpeg >/dev/null 2>&1 || ! command -v ffprobe >/dev/null 2>&1; then
  install_ffmpeg
  if ! command -v ffmpeg >/dev/null 2>&1 || ! command -v ffprobe >/dev/null 2>&1; then
    err "FFmpeg 安装后仍不可用,请检查 PATH。"
    exit 1
  fi
fi
ok "FFmpeg 就绪: $(ffmpeg -version | head -1 | awk '{print $3}')"

# ---------- 探测源视频 ----------
probe() { ffprobe -v error -select_streams v:0 -show_entries "$1" -of default=noprint_wrappers=1:nokey=1 "$INPUT" 2>/dev/null | head -1; }
SRC_CODEC="$(probe stream=codec_name)"
SRC_W="$(probe stream=width)"
SRC_H="$(probe stream=height)"
SRC_BR="$(ffprobe -v error -show_entries format=bit_rate -of default=noprint_wrappers=1:nokey=1 "$INPUT" 2>/dev/null | head -1)"
SRC_DUR="$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$INPUT" 2>/dev/null | head -1)"
SRC_SIZE_B="$(wc -c < "$INPUT" | tr -d ' ')"

human_size() { awk -v b="$1" 'BEGIN{ split("B KB MB GB TB",u," "); i=1; while(b>=1024 && i<5){b/=1024;i++} printf "%.1f %s", b, u[i] }'; }
info "源视频: ${SRC_CODEC:-?} ${SRC_W:-?}x${SRC_H:-?}  码率 ${C_DIM}$( [ -n "${SRC_BR:-}" ] && awk -v b="$SRC_BR" 'BEGIN{printf "%.1f Mbps", b/1000000}' || echo "?")${C_RST}  体积 $(human_size "$SRC_SIZE_B")"

# ---------- 输出文件名(不覆盖)----------
if [ -z "$OUTPUT" ]; then
  dir="$(dirname "$INPUT")"; base="$(basename "$INPUT")"; stem="${base%.*}"
  OUTPUT="$dir/${stem}_compressed.mp4"
  n=2
  while [ -e "$OUTPUT" ]; do OUTPUT="$dir/${stem}_compressed_v${n}.mp4"; n=$((n+1)); done
fi

# ---------- 编码 ----------
info "压缩中(H.265 / CRF ${CRF} / preset slow)… 大文件可能要几分钟"
ffmpeg -hide_banner -loglevel error -stats -y \
  -i "$INPUT" \
  -c:v libx265 -crf "$CRF" -preset slow -tag:v hvc1 \
  -c:a aac -b:a 128k \
  "$OUTPUT"

# ---------- 校验完整性(避免截断/损坏)----------
OUT_DUR="$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$OUTPUT" 2>/dev/null | head -1 || true)"
if [ -z "${OUT_DUR:-}" ]; then
  err "输出文件无法读取(可能损坏/未写完)。请重试。"
  exit 1
fi
# 时长偏差 > 1 秒视为异常
if [ -n "${SRC_DUR:-}" ]; then
  diff="$(awk -v a="$SRC_DUR" -v b="$OUT_DUR" 'BEGIN{d=a-b; if(d<0)d=-d; print (d>1)?"bad":"ok"}')"
  if [ "$diff" = "bad" ]; then
    warn "输出时长($OUT_DUR)与源($SRC_DUR)差异较大,请抽查画面。"
  fi
fi

# ---------- 汇报 ----------
OUT_SIZE_B="$(wc -c < "$OUTPUT" | tr -d ' ')"
PCT="$(awk -v o="$SRC_SIZE_B" -v n="$OUT_SIZE_B" 'BEGIN{ if(o>0) printf "%.1f", (1-n/o)*100; else print "?" }')"
echo
ok "完成 → $OUTPUT"
printf "  原始: %s\n  压缩: %s\n  ${C_GRN}缩减: %s%%${C_RST}\n" "$(human_size "$SRC_SIZE_B")" "$(human_size "$OUT_SIZE_B")" "$PCT"
echo "${C_DIM}  文字发虚?用更小的 CRF 重压(更清晰更大):$0 \"$INPUT\" 24${C_RST}"
