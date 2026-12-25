# hyprland-tencent-fixes

[English](README.md)

让腾讯会议、QQ 和微信在 Hyprland 上正常工作的补丁。

| 应用 | 问题 | 修复方式 |
| --- | --- | --- |
| 腾讯会议 | 选完屏幕后共享没有开始 | `LD_PRELOAD` 库，等选完屏幕再开始共享 |
| QQ | 提示复制成功，剪贴板里却没有 | `LD_PRELOAD` 库，把 X11 剪贴板转到 Wayland |
| 微信 | 画面裁切变形、输入法无效、只能发送沙箱目录里的文件 | 启动脚本：XWayland、fcitx、不用沙箱 |

所有文件都装在 `~/.local` 下，不需要 root，也不修改软件包文件，所以升级软件不会覆盖补丁。

## 安装

```sh
git clone https://github.com/remyhuang03/hyprland-tencent-fixes
cd hyprland-tencent-fixes
./install.sh              # 安装本机已有应用的补丁
./install.sh qq wechat    # 或者只装其中几个
```

装完后**彻底退出**应用（包括托盘图标）再重新打开。

如果从终端启动，`~/.local/bin` 要排在 `PATH` 里 `/usr/bin` 的前面。从应用菜单启动则没有这个要求。

Arch Linux 上的依赖：

```sh
sudo pacman -S --needed gcc pkgconf qt5-base libx11 xclip wl-clipboard file imagemagick jq
```

卸载：`./install.sh --uninstall`。不会动聊天记录和应用数据。

## 腾讯会议：无法共享屏幕

腾讯会议调用 portal 的 `SelectSources` 后不等结果，立刻调用 `Start`。`xdg-desktop-portal-hyprland` 在 `SelectSources` 阶段弹出选择窗口，此时你还没选完，portal 就用 `Sources not selected` 拒绝了 `Start`，会话随之关闭。KDE 在 `Start` 阶段才弹窗，所以没有这个问题。

`wemeet/portal_fix.cpp` 拦截 `QDBusConnection::call`，遇到这个错误就每 0.1 秒重试一次，直到选完或取消。

选择窗口打开期间，腾讯会议的界面会暂时没有响应。

## QQ：复制的内容不在剪贴板里

QQ 的窗口是 Wayland 的，原生模块 `wrapper.node` 却用 X11 写剪贴板。只有 X11 窗口有焦点时，Hyprland 才会把 X11 剪贴板同步到 Wayland，而 QQ 永远不满足这个条件。

`qq/clipboard_hook.c` 在 QQ 每次复制后启动 `qq/x11-to-wayland-clipboard`，由它转交给 `wl-copy`。QQ 会把 JPEG 也标成 `image/png`，脚本会把它转成真正的 PNG。

`wl-copy` 一次只能提供一种格式，优先级是图片、文件、文字、HTML。因此复制图文混排的消息时，只会保留其中一种。

安装后可以运行 `qq/test.sh` 检查，不需要打开 QQ。它会覆盖当前剪贴板。

## 微信：显示、输入法和文件

- **显示**：微信自带的 Qt 5 在 Wayland 下不遵守 Hyprland 分配的窗口大小，所以改用 XWayland。开启 `xwayland:force_zero_scaling` 时，脚本会把启动时聚焦的显示器的缩放用在所有显示器上。微信运行时不能切换缩放，否则窗口边缘会花屏或画面被裁切。想换成另一个缩放，先聚焦到那个显示器，再重启微信。
- **输入法**：设置 `QT_IM_MODULE=fcitx`。如果环境里已经有这个变量，就用原来的值。
- **文件**：直接运行 `/opt/wechat/wechat`，不经过 AUR `wechat` 包的 `portable` 沙箱，文件选择器可以访问所有目录。

> [!WARNING]
> 不用沙箱意味着微信能读取你的用户账号能读取的所有文件。如果你更看重隔离，请不要安装微信的补丁。

### 保留沙箱版微信的聊天记录

沙箱版的数据在 `~/.local/share/WeChat_Data`。**第一次启动之前**先退出微信、备份这个目录，再建立链接：

```sh
ln -s ~/.local/share/WeChat_Data/.xwechat ~/.xwechat
ln -s ~/.local/share/WeChat_Data/xwechat_files ~/Documents/xwechat_files
```

如果没有 `~/Documents` 目录，第二个链接应放在 `~/xwechat_files`。链接放错位置时，微信会新建一个空的数据目录，原来的记录不会丢，改好链接重启即可。

### 候选窗太小

XWayland 程序的候选窗由 fcitx5 按 96 DPI 绘制，在高分屏上会偏小。在 `~/.config/fcitx5/conf/classicui.conf` 里把字号乘以显示器缩放，再把 Wayland 的 DPI 除以同一个数，Wayland 程序里的候选窗就保持原样。以缩放 1.6、原字号 10 为例：

```ini
Font="Sans 16"
ForceWaylandDPI=60
```

然后重启 fcitx5，或者运行：

```sh
busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 ReloadAddonConfig s classicui
```

## 测试环境

Arch Linux，2026 年 12 月：

| 软件 | 版本 |
| --- | --- |
| Hyprland | 0.57.2 |
| xdg-desktop-portal / -hyprland | 1.22.2 / 1.5.0 |
| `wemeet-bin` | 3.26.10.401 |
| `linuxqq-appimage` | 3.2.36 |
| `wechat-bin` | 4.1.13.26 |
| fcitx5 | 5.1.25 |

验证程度：

- **微信**：在真实应用里测过显示、中文输入、发送主目录之外的文件。
- **腾讯会议**：在隔离的 portal 环境里用相同的调用顺序测过，还没有在真实会议里确认。
- **QQ**：hook 用 `qq/test.sh` 测过，转发脚本用 QQ 真实复制的图片测过，还没有在登录状态下完整确认。

其他版本或打包方式没有测过。欢迎提 issue 告诉我结果。

## 许可证

[MIT](LICENSE)。本项目与腾讯无关，仓库里不包含腾讯的代码或文件。
