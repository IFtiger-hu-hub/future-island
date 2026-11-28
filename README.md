# Future Island

专为 **KDE Plasma 6 (Wayland)** 打造的高性能、低内存、可扩展灵动岛悬浮工作台。  
基于极薄 **C++ / Qt 6 + LayerShellQt + KWin 合成器级毛玻璃 (`ext_background_effect_v1`)** 宿主与 **QML 热重载 Widget 插件体系**。

## 核心特性

- **165Hz / VRR 解析弹簧动画**：`SpringValue` 驱动的 VSync 锁定动力学动画，随时可打断、速度守恒，静止时零 CPU 唤醒。
- **不切窗口、不抢焦点**：默认 `KeyboardInteractivityNone` 悬浮于 `Overlay` 层，仅在点击输入「待办 / 短记 / 搜索」时临时接管键盘；支持全透明画布 + 动态 `QWindow::setMask` 点击穿透。
- **显示大小 & 宽度模式正交调节**：
  - **显示大小（`75% ~ 135%`）**：整体等比缩放工作台高度、卡片排版、字体与图标。
  - **三种宽度模式**：支持 **占满屏幕宽度（`full`）**、**按当前分页内容自适应（`auto`）**、以及 **直接拖拽左右边缘指定宽度（`custom`）**。
- **KWin 真·实时毛玻璃**：动态对接 `KF6WindowSystem` (`KWindowEffects::enableBlurBehind`)，无需截屏、显卡零额外拷贝。
- **极致性能与内存**：
  - 核显专属路径：自动固定 Mesa EGL（屏蔽 Hybrid GPU 下 NVIDIA EGL 误载），纯 C++ 读取 `/proc/*`、`statvfs`、`sysfs (i915/xe/amdgpu)` 与 `QtDBus (MPRIS2)`，**绝不唤醒 NVIDIA 独显**。
  - 收起即冻结：定时采样自动停表，收起后自动执行 QML GC、`QPixmapCache` 清理与 `malloc_trim(0)` 归还空闲堆页。
- **Directory-as-Plugin 热重载生态**：在 `~/.config/future-island/widgets/<name>/` 放入 `manifest.json` 和 `Widget.qml`，保存即 100ms 内实时热刷新。

---

## 安装

### 方式一：下载 GitHub Releases RPM 安装包（推荐）

前往 [Releases](https://github.com/IFtiger-hu-hub/future-island/releases) 下载对应发行版的 `.rpm` 包（CI 自动构建 **openSUSE Tumbleweed** 与 **Fedora** 安装包）：

```bash
# openSUSE Tumbleweed
sudo zypper install ./future-island-*.opensuse_tumbleweed.x86_64.rpm

# Fedora
sudo dnf install ./future-island-*.fedora.x86_64.rpm
```

### 方式二：从源码编译安装

依赖：`cmake >= 3.22`、`ninja`、`gcc-c++`、Qt 6（`Core` / `Gui` / `Qml` / `Quick` / `QuickControls2` / `DBus` / `Network` / `Wayland`）与 `LayerShellQt`。

```bash
git clone https://github.com/IFtiger-hu-hub/future-island.git
cd future-island

cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build -j
sudo cmake --install build
```

本地调试可直接运行构建产物：

```bash
./build/future-island
```

---

## KDE 全局快捷键与开机自启

1. **绑定快捷键（例如 `Meta+Space` 或 `Meta+Tab`）**：
   打开 **系统设置 → 键盘 → 快捷键 → 添加命令**：
   ```bash
   islandctl toggle
   ```
2. **开机自动启动（systemd 用户服务）**：
   安装 RPM 或执行 `cmake --install` 后，可直接启用用户级 systemd 服务：
   ```bash
   systemctl --user enable --now future-island.service
   ```

---

## `islandctl` CLI 命令行用法

任意脚本、构建工具或 AI Agent 都可以通过 `islandctl` 直接控制灵动岛或推送实时活动：

```bash
# 切换 / 展开 / 收起
islandctl toggle
islandctl show
islandctl hide

# 切换工作台页面（home / focus 或自定义页面 id）
islandctl page focus

# 调节显示大小（0.75 ~ 1.35）与宽度模式（full / auto / custom）
islandctl scale 1.15
islandctl width full
islandctl width auto
islandctl width custom 820

# 推送顶部紧凑进度 / Toast 提醒（未展开时自动以灵动岛胶囊弹出）
islandctl push --title "项目构建中" --body "Release 编译" --progress 0.65 --ttl 4000

# 强制热重载所有 QML Widget
islandctl reload

# 查看当前状态、掩码尺寸与独占/PSS/RSS 内存；手动触发内存回收
islandctl status
islandctl trim

# 退出守护进程
islandctl quit
```

---

## 3 分钟开发一个新 Widget 插件

在 `~/.config/future-island/widgets/my-widget/` 创建两个文件（保存立即生效，无需重启）：

### 1. `manifest.json`
```json
{
  "id": "my-widget",
  "name": "我的卡片",
  "description": "自定义工作台插件示例",
  "page": "home",
  "order": 60,
  "weight": 1.0,
  "preferredWidth": 260,
  "enabled": true,
  "entry": "Widget.qml"
}
```
> 若希望新建独立分页，只需把 `"page"` 设为新名称（如 `"dev"`），顶栏左上角会自动出现对应分页图标。

### 2. `Widget.qml`
```qml
import QtQuick
import QtQuick.Layouts
import IslandKit 1.0

IslandCard {
    padding: 12

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        Text {
            text: "Hello Future Island"
            color: Theme.textPrimary
            font.family: Theme.fontUi
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        Text {
            text: "CPU: " + Math.round(sys.cpuPercent) + "% · 内存: " + sys.memUsedGb.toFixed(1) + "G"
            color: Theme.textSecondary
            font.family: Theme.fontMono
            font.pixelSize: 11
        }
    }
}
```

### 插件可用的全局变量与组件
- **设计系统 (`import IslandKit 1.0`)**：`Theme`、`IslandCard`、`RingGauge`、`GlassButton`、`SpringValue`
- **内置服务上下文**：
  - `sys`: `cpuPercent`, `gpuPercent`, `memPercent`, `memUsedGb`, `memTotalGb`, `diskPercent`, `diskUsedGb`, `diskTotalGb`, `batteryPercent`, `batteryCharging`, `wifiConnected`
  - `media`: `hasPlayer`, `playing`, `title`, `artist`, `artUrl`, `playerName`, `playPause()`, `next()`, `previous()`
  - `store`: `todos`, `pendingTodoCount`, `noteText`, `addTodo()`, `toggleTodo()`, `removeTodo()`, `setNoteText()`, `configValue()`, `setConfigValue()`
  - `apps`: `dockApps`, `searchApps()`, `launchApp()`
  - `shell`: `expanded`, `activePage`, `uiScale`, `widthMode`, `customWidth`, `pushToast({...})`, `setKeyboardFocusNeeded(bool)`

---

## 开源协议

本项目基于 [GNU General Public License v3.0](LICENSE) 开源。
