---
name: compress-video
description: Use when the user wants to shrink/compress a video file, reduce its size for sharing or upload, or asks "make this video smaller" / "压缩视频" / "把视频压小" / mentions a video being too big to send. Handles MP4/MOV/AVI/MKV/WebM and auto-installs FFmpeg if missing.
---

# Compress Video

## Overview
大多数视频码率虚高(尤其录屏、手机直出),用 **H.265/HEVC + CRF** 重编码即可在肉眼几乎无损的前提下把体积砍到原来的 5%~20%。本 skill 封装了一个跨平台脚本,**缺 FFmpeg 会自动检测并安装**,然后探测源码率 → 重压 → 校验完整性 → 报告缩减比例。

实测:1080p60、19 Mbps、270 MB 的录屏 → 17.5 MB(↓93.5%),分辨率/时长不变。

## When to Use
- 视频太大,要发微信/邮件/上传平台
- 录屏、演示、课程视频体积虚高
- 用户说「压缩这个视频」「把视频弄小点」「make this smaller」

不适用:已经是低码率小文件(再压收益小)、需要无损归档、需要换分辨率/裁剪等复杂编辑(那是另一回事)。

## How to Use
直接调脚本,传入视频路径:

```bash
scripts/compress-video.sh <输入文件> [CRF默认28] [输出文件]
```

- **CRF** = 质量档位,越小越清晰、文件越大。默认 **28**(通用,缩减最猛)。
  - 真人实拍 / 一般内容 → 28 够用
  - **带文字/UI 的录屏** → 用 **23~25**,避免小字发虚
- 输出默认在源文件同目录,命名 `<原名>_compressed.mp4`,**不覆盖原文件**(同名自动加 `_v2`)。

脚本会自己:检测 ffmpeg/ffprobe → 缺则按系统(macOS=brew / Linux=apt·dnf·pacman·zypper·apk / Windows=winget·choco·scoop)自动安装 → 探测源视频 → 编码 → 校验输出时长(防截断损坏)→ 打印原始/压缩体积与缩减%。

## Quick Reference
| 场景 | 命令 |
|---|---|
| 通用压缩 | `scripts/compress-video.sh in.mp4` |
| 录屏/文字多,要清晰 | `scripts/compress-video.sh in.mp4 24` |
| 指定输出名 | `scripts/compress-video.sh in.mp4 28 out.mp4` |
| 更狠(可接受糊) | `scripts/compress-video.sh in.mp4 30` |

CRF 经验值:18≈视觉无损 · 23 高质量 · 28 默认 · 32 偏糊。每 +6 体积约减半。

## Prerequisites
- **bash**(macOS/Linux 自带;Windows 用 Git Bash 或 WSL)
- **FFmpeg**(含 ffprobe)——没装脚本会自动装;Linux 自动安装需要 `sudo`
- 自动安装依赖各系统的包管理器:macOS 需先有 Homebrew

## Common Mistakes
- **压完立刻 ffprobe 报 "moov atom not found"**:不是损坏,是编码还没跑完(moov 写在文件末尾)。等脚本打印「完成」再验证——脚本已内置完整性校验。
- **文字发虚**:CRF 太大,改用 23~25 重压。
- **几乎没压小**:源本来就是低码率,或已是 H.265 小文件,属正常。
- **想换分辨率省更多**:可手动加 `-vf scale=1280:-2`,但那是有损降清晰度,默认不做。
