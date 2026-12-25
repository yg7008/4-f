<h1 align="center">
  <img src="assets/images/512x512_logo.png" alt="Focus 图标" width="112" height="112"/>
  <br>
  Focus（四象限桌面任务管理）
</h1>

<p align="center"><strong>基于艾森豪威尔四象限法则的离线任务管理工具</strong></p>
<p align="center"><i>专注 Windows 桌面端高效体验 · 完全离线 · 数据本地存储 · 基于 Flutter 构建</i></p>

<div align="center">
  <a href="https://github.com/yg7008/4-f/releases/latest">
    <img alt="GitHub Release" src="https://img.shields.io/github/v/release/yg7008/4-f?style=flat&color=D1BCFF&labelColor=202124"/>
  </a>
  <a href="https://github.com/yg7008/4-f/releases">
    <img alt="Downloads" src="https://img.shields.io/github/downloads/yg7008/4-f/total?style=flat&color=D1BCFF&label=Downloads&labelColor=202124"/>
  </a>
  <img src="https://img.shields.io/badge/Platform-Windows-D1BCFF?style=flat&logo=windows&labelColor=202124"/>
  <img src="https://img.shields.io/badge/Flutter-3.35.2-D1BCFF?style=flat&logo=flutter&labelColor=202124"/>
  <img src="https://img.shields.io/badge/License-GPL_v3.0-D1BCFF?style=flat&labelColor=202124"/>
</div>

---

## 下载与安装（Windows）

前往 [GitHub Releases](https://github.com/yg7008/4-f/releases/latest) 下载最新版本：

- **安装版（推荐）**：`Focus-windows-<版本号>-x64-setup.exe`
  - 支持当前用户免管理员权限安装，自动创建开始菜单与可选桌面快捷方式。
- **便携免安装版**：`Focus-windows-<版本号>-x64-portable.zip`
  - 解压后直接运行目录中的 `focus.exe` 即可使用。
- 所有发行包均附带对应的 `.sha256` 校验文件。

---

## 核心特性

### 艾森豪威尔四象限管理

| | 重要 | 不重要 |
|---|---|---|
| **紧急** | 立即去做（Do First） | 委派他人（Delegate） |
| **不紧急** | 计划安排（Schedule） | 尽量减少（Eliminate） |

### Windows 桌面端体验

- **四象限桌面布局优化**：专为大屏与键盘操作设计的四象限视图、二级视图与侧边任务抽屉，支持象限自定义与拖拽移动任务。
- **逾期桌面弹窗提醒**：任务逾期时弹出桌面提醒窗口，配合系统原生通知，避免重要待办遗漏。
- **任务附件与图片支持**：支持为任务添加、预览图片及文件附件，方便记录上下文信息。
- **快速任务解析与命令面板**：支持快速输入解析任务，随时通过全局快捷键唤起命令面板。
- **专注模式（Focus Mode）**：按象限聚焦当前要事，减少视觉干扰。
- **系统托盘与后台常驻**：支持最小化/关闭到系统托盘，在托盘菜单快速新建任务、唤起主界面或打开命令面板。
- **完全离线与隐私优先**：无需账号、无云端强制同步、无追踪与广告，全部数据通过 Hive 存储在本地设备。

---

## Windows 快捷键

| 快捷键 | 功能 |
|---|---|
| `Ctrl + K` | 全局唤起命令面板（窗口未聚焦时也可用） |
| `Ctrl + N` | 新建任务 |
| `Ctrl + F` | 切换专注模式 |
| `Ctrl + H` | 显示 / 隐藏已完成任务 |
| `Ctrl + ,` | 打开设置 |
| `Ctrl + /` 或 `F1` | 查看快捷键帮助 |
| `1` `2` `3` `4` | 快速切换对应四象限 |

---

## 技术栈

- **UI 框架**：Flutter `3.35.2`
- **状态管理**：Riverpod
- **本地存储**：Hive
- **桌面集成**：`window_manager`、`tray_manager`、`hotkey_manager`、`flutter_local_notifications`

---

## 本地构建与自动发版

### 本地构建 Windows Release

```bash
flutter pub get
flutter build windows --release --build-name=3.1.0 --build-number=1
```

构建产物位于 `build/windows/x64/runner/Release/`。

### 自动发版（GitHub Actions）

本仓库已配置 Windows 自动发布流水线（[windows-release.yml](.github/workflows/windows-release.yml)）：

1. 更新 [RELEASE_NOTES_WINDOWS.md](RELEASE_NOTES_WINDOWS.md) 中的更新日志并提交到 `main`。
2. 创建并推送 `vX.Y.Z`（或 `windows-X.Y.Z`）标签：
   ```bash
   git tag -a v3.1.0 -m "Focus Windows v3.1.0"
   git push origin v3.1.0
   ```
3. GitHub Actions 会自动在 `windows-latest` 上编译、打包安装版 `.exe` 与便携版 `.zip`（含 `.sha256`）并发布到 GitHub Releases。

---

## 问题反馈

如有 Bug 或功能建议，欢迎提交 [GitHub Issues](https://github.com/yg7008/4-f/issues)。

## 开源协议与致谢

- 本项目基于 [Appaxaap/Focus](https://github.com/Appaxaap/Focus) 进行桌面端定制与增强。
- 遵循 **GPL v3.0** 开源协议，详见 [LICENSE](LICENSE)。
