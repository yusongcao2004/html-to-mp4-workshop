# HTML to MP4 workshop

[English](README.md) · 简体中文 · [Deutsch](README.de.md)

我画了一个沿 8 字形移动的点。一个方块每半秒闪一次。导出场景时，我在每次闪烁时加一声短音。我会检查成片，因为即使帧完整，也可能生成一个没有声音的 MP4。

## 预览和导出

做无声预览时，我在浏览器里打开 `scene.html`，拖动时间滑块。

导出时，我用 Node.js 20 或更高版本，以及 PATH 上带 libx264 和 AAC 编码器的 FFmpeg。我在仓库目录下用 npm 安装 `package.json` 里列出的包。也可以把 `NODE_PATH` 指向一个已经装有这些包的目录。

渲染器先尝试 Playwright 的 Chromium。要用它，我需要与已安装的 Playwright 版本对应的 Chromium 构建。如果这个可执行文件不存在，或者 macOS 沙盒阻止它启动，渲染器可以改用可选的 `@napi-rs/canvas` 包来绘制同一个场景。

我在仓库目录下、在兼容 POSIX 的 shell 中运行下面的命令。它会新建一个临时目录，编码成功后打印影片的位置。

```sh
work=$(mktemp -d) &&
work=$(CDPATH= cd -P "$work" && pwd -P) &&
node render.mjs "$work/frames" &&
sh encode.sh "$work/frames" 20 "$work/orbit.mp4" &&
printf '%s\n' "$work/orbit.mp4"
```

影片为 640 × 360 像素，H.264 视频加单声道 AAC 音频。在 20 fps 下，200 帧覆盖十秒。最后一帧从 9.95 秒开始。每次导出我都用新的帧目录和新的影片文件名。

## 测试

```sh
./tests/run.sh
```

媒体检查需要 Python 3.9 或更高版本以及 ffprobe。可以设置 `PYTHON` 来选择解释器。对每个可用的渲染器，测试会以 8 fps 生成一秒的片段，检查音视频轨道，并在解码后测量闪烁和音调。随后测试会从一份副本中去掉音频，要求校验器报告缺失的轨道。一份保存好的纯视频报告只用 Python 就能演练同样的失败情况。

我会看跳过信息，了解哪些检查不可用。校验说明里有保存的失败案例，以及检查十秒影片的命令。[Verification and playback notes](verify.md)
