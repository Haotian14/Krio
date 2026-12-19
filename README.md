# Krio

菜单栏里的一套 Mac 工具。需要 Apple 芯片，系统为 macOS 14 或更高版本。

下载：[Haotian14/Krio 发布页](https://github.com/Haotian14/Krio/releases)

这是基于 [Kristoper-sw/Krio](https://github.com/Kristoper-sw/Krio) 的非官方版本。应用和 DMG 使用临时签名，未经 Apple 公证，macOS 可能会阻止打开。请确认下载来源，再按发布页的说明核对 SHA-256 校验值。安装前请退出已有的 Krio，再将应用拖到“应用程序”。更新后可能需要重新授予权限。

第一次打开会走出引导，并装上「Kris 推荐」。可以关掉其中某一项，列表之外的功能不能安装。没有账号，也没有订阅。

新安装会打开灵动岛。活动里默认开着音量、亮度、键盘灯、麦克风、电池、配件、截图预览和切歌；剪贴板通知和输入法切换默认关着。窗口切换默认是图标排。

<p align="center">
  <img alt="应用图标" src="docs/readme/icon.png" width="128">
</p>

<p align="center">
  <img alt="菜单栏打开后的面板" src="docs/readme/menubar.png" width="332">
</p>

## 里面有什么

功能页只列出下面这些。

### 窗口切换

用快捷键在 App 和窗口之间切换。默认是图标排，不截取窗口画面。标题列表是每个窗口一行。打开窗口预览后，需要屏幕录制权限，画面才会出现在图标旁边。

<p align="center">
  <img alt="图标排和标题列表" src="docs/readme/switcher-rows.gif" width="560">
</p>

<p align="center">
  <img alt="窗口预览" src="docs/readme/switcher-preview.gif" width="560">
</p>

### 灵动岛

在摄像头切口附近显示正在听的音乐、歌词和均衡器、通知、计时器、队列、手势和配件。也可以看 Claude、Codex 等代理的本地用量和进行中的任务。没有切口的显示器上，灵动岛会浮成一条胶囊。

在线歌词默认开着：歌名、艺人、专辑和时长会发给 [lrclib.net](https://lrclib.net)。可以在灵动岛的音乐设置里关掉。

<p align="center">
  <img alt="灵动岛里的音乐" src="docs/readme/island.png" width="560">
</p>

<p align="center">
  <img alt="灵动岛里的计时器" src="docs/readme/island-activities.png" width="560">
</p>

### 截图、录屏和识别

- **截图。** 选取区域、窗口或整个屏幕，也可以滚动截取长页面，然后标注和裁切。上传到外部链接默认关着。
- **屏幕录制。** 分开录制系统声音和麦克风，可以修剪、模糊隐私内容，并导出视频或 GIF。
- **从屏幕复制文字。** 在屏幕上框选一块区域，用本机识别文字，也可以读取二维码。
- **媒体工具。** 在本机压缩视频、转换图片、制作 GIF，并从图片里提取文字。

<p align="center">
  <img alt="截图编辑" src="docs/readme/screenshot.png" width="680">
</p>

<p align="center">
  <img alt="录屏修剪" src="docs/readme/recorder.png" width="680">
</p>

<p align="center">
  <img alt="从图片提取文字" src="docs/readme/ocr.png" width="640">
</p>

<p align="center">
  <img alt="压缩视频" src="docs/readme/media.png" width="640">
</p>

### 剪贴板和便签

- **剪贴板历史。** 在本机保存复制过的文字、图片和文件，可以搜索、固定，再用快捷键贴回去。
- **便签。** 自动保存的多标签笔记，可以预览 Markdown，放在浮动窗口或灵动岛里。

<p align="center">
  <img alt="剪贴板历史" src="docs/readme/clipboard.png" width="420">
</p>

<p align="center">
  <img alt="便签" src="docs/readme/scratchpad.png" width="520">
</p>

### 系统监视

在菜单栏和面板里看 CPU、GPU、内存、网络、磁盘和电源，包括温度和历史曲线。也可以在占用持续偏高、磁盘空间不足或电量偏低时提醒你。菜单栏上的网络速度是本机网卡计数。

<p align="center">
  <img alt="系统监视" src="docs/readme/monitor-panel.png" width="332">
</p>

## 联网

没有统计，也没有崩溃上报。

- 默认自动检查 Haotian14/Krio 的新版本，可在设置里关闭。点击更新会打开对应的 GitHub 发布页，需手动下载并安装。
- 在线歌词见上面。关掉之后不再把正在听的歌发出去。
- AI 代理默认不安装在新电脑上。打开之后，价格表从公开的价目文件更新；额度由这台 Mac 上的 Claude Code 或 Codex 用它们自己的登录去查询。
- 上传截图、上传录屏和发送反馈都要你亲手操作。这三项会把内容发到外部服务器。

## 自己编译

需要 Xcode 命令行工具。

```sh
git clone https://github.com/Haotian14/Krio.git
cd Krio
./build.sh --dev
```

开发版和正式包都生成在 `build/stage.noindex/`，不会出现在启动台。正式包：

```sh
./build.sh
```

## 发布版本

在要发布的提交上创建标签，推送到 `Haotian14/Krio`。例如，先确认远端名称，再推送尚未使用的版本号。

```sh
git remote -v
git tag v3.4.12
git push https://github.com/Haotian14/Krio.git v3.4.12
```

[Krio release](https://github.com/Haotian14/Krio/actions/workflows/krio-release.yml) 从标签读取版本号，只修改构建机上的 Info.plist。构建和测试通过后，工作流会发布 DMG 和同名的 `.sha256` 文件。无需配置签名证书。使用 `v3.4.13-beta.1`、`v3.4.13-rc.1` 或 `v3.4.13-alpha.1` 这样的标签可发布预览版。

## 许可

源代码以 [GPL-3.0 或更高版本](LICENSE) 发布。
