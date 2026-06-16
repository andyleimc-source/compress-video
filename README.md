# compress-video

一个 **Claude Code / Claude Agent skill**,也是一个能独立跑的命令行视频压缩工具。

用 **H.265/HEVC + CRF** 重编码,把码率虚高的视频(尤其录屏、手机直出)在肉眼几乎无损的前提下压到原来的 5%~20%。**没装 FFmpeg 会自动检测并安装**,克隆下来就能用。

> 实测:1080p60、19 Mbps、270 MB 的录屏 → **17.5 MB(↓93.5%)**,分辨率/时长不变。

## 它解决什么

像 videosmaller.com 这类在线压缩工具,背后就是 FFmpeg。它们的"黑科技"其实是:多数视频码率远高于实际需要,重编码一遍自然大幅缩小。本工具把这套做成本地脚本——**不上传、无大小限制、无隐私顾虑**。

## 直接当命令行用

```bash
git clone https://github.com/andyleimc-source/compress-video.git
cd compress-video
./scripts/compress-video.sh 你的视频.mp4
```

输出在源文件同目录,命名 `<原名>_compressed.mp4`,**不覆盖原文件**。

### 参数

```bash
./scripts/compress-video.sh <输入文件> [CRF默认28] [输出文件]
```

- `CRF` 质量档位:越小越清晰、文件越大。默认 **28**(通用)。
  - 真人/一般内容 → 28
  - **带文字/UI 的录屏** → 用 **23~25**(避免小字发虚)
- CRF 经验值:`18`≈视觉无损 · `23` 高质量 · `28` 默认 · `32` 偏糊。每 +6 体积约减半。

```bash
./scripts/compress-video.sh demo.mp4          # 默认 CRF 28
./scripts/compress-video.sh demo.mp4 24       # 更清晰(录屏推荐)
./scripts/compress-video.sh demo.mp4 28 out.mp4
```

## 当 Claude Code skill 用

把仓库克隆/软链到 skills 目录,Claude 在你说"压缩这个视频"时会自动调用:

```bash
git clone https://github.com/andyleimc-source/compress-video.git ~/.claude/skills/compress-video
```

之后对 Claude 说「帮我压缩 xxx.mp4」即可。

## 环境要求

| 依赖 | 说明 |
|---|---|
| **bash** | macOS/Linux 自带;Windows 用 Git Bash 或 WSL |
| **FFmpeg**(含 ffprobe) | 没装脚本会**自动安装** |

自动安装走各系统包管理器:

- **macOS** → Homebrew(`brew install ffmpeg`,需先装 Homebrew)
- **Linux** → apt / dnf / pacman / zypper / apk(需 `sudo`)
- **Windows** → winget / choco / scoop

## 工作原理

1. 检测 `ffmpeg`/`ffprobe`,缺则按系统自动安装
2. `ffprobe` 探测源视频编码、分辨率、码率、体积
3. `ffmpeg -c:v libx265 -crf <CRF> -preset slow -tag:v hvc1 -c:a aac -b:a 128k` 重编码
4. 校验输出时长(防截断/损坏),打印原始/压缩体积与缩减比例

## 常见问题

- **压完 ffprobe 报 `moov atom not found`** → 不是损坏,是编码没跑完(moov 写在末尾)。等脚本打印"完成"。脚本已内置完整性校验。
- **文字发虚** → CRF 太大,用 23~25 重压。
- **几乎没压小** → 源本来就是低码率 / 已是 H.265 小文件,正常。

## License

MIT
