# hyprland-tencent-fixes

[简体中文](README.zh-CN.md)

Fixes that make Tencent Meeting, QQ and WeChat work on Hyprland.

| App | Problem | Fix |
| --- | --- | --- |
| Tencent Meeting | Screen sharing never starts after you pick a screen | `LD_PRELOAD` library that waits for the picker |
| QQ | "Copied" is shown, but the clipboard stays unchanged | `LD_PRELOAD` library that forwards the X11 clipboard to Wayland |
| WeChat | Cropped window, no input method, can only send files from the sandbox folder | Launcher: XWayland, fcitx, no sandbox |

Everything is installed under `~/.local`. It needs no root and changes no package files, so app updates do not overwrite it.

## Install

```sh
git clone https://github.com/remyhuang03/hyprland-tencent-fixes
cd hyprland-tencent-fixes
./install.sh              # fixes for the apps found on this machine
./install.sh qq wechat    # or only some of them
```

Then **quit the app fully**, tray icon included, and start it again.

To start the apps from a terminal, `~/.local/bin` must come before `/usr/bin` in `PATH`. The application menu works either way.

Dependencies on Arch Linux:

```sh
sudo pacman -S --needed gcc pkgconf qt5-base libx11 xclip wl-clipboard file imagemagick jq
```

Uninstall with `./install.sh --uninstall`. Chat history and app data are not touched.

## Tencent Meeting: screen sharing

Tencent Meeting calls the portal's `SelectSources` and then `Start` at once, without waiting for the result. `xdg-desktop-portal-hyprland` shows its picker during `SelectSources`, so `Start` arrives too early, is rejected with `Sources not selected`, and the session closes. KDE shows its picker during `Start`, which hides the bug.

`wemeet/portal_fix.cpp` wraps `QDBusConnection::call` and retries every 0.1 s on that error, until you pick a screen or cancel. The Tencent Meeting window does not respond while the picker is open.

## QQ: clipboard

QQ's window is a Wayland one, but its native module `wrapper.node` copies through X11. Hyprland only forwards the X11 clipboard to Wayland while an X11 window has focus, which QQ never has.

After each copy, `qq/clipboard_hook.c` starts `qq/x11-to-wayland-clipboard`, which passes the content to `wl-copy`. QQ also labels JPEG data as `image/png`, so the script converts it to a real PNG.

`wl-copy` offers one format at a time, in this order: image, files, text, HTML. A message that mixes text and images keeps only one of them.

Run `qq/test.sh` after installing to check it without QQ. It replaces your clipboard.

## WeChat: display, input method, files

- **Display**: WeChat's bundled Qt 5 ignores the window size Hyprland assigns on Wayland, so it runs on XWayland. With `xwayland:force_zero_scaling` on, the launcher applies the scale of the monitor focused at start to every monitor. WeChat cannot switch scales while running: it would show garbage at the edges or a cropped window. To use another scale, focus that monitor and restart WeChat.
- **Input method**: sets `QT_IM_MODULE=fcitx`, unless the variable is already set.
- **Files**: runs `/opt/wechat/wechat` directly instead of through the `portable` sandbox of the AUR `wechat` package, so the file picker reaches every folder.

> [!WARNING]
> Without the sandbox, WeChat can read every file your user account can read. Do not install the WeChat fix if you prefer the isolation.

### Keep the chat history of the sandboxed WeChat

The sandboxed version keeps its data in `~/.local/share/WeChat_Data`. **Before the first start**, quit WeChat, back up that folder, and link it:

```sh
ln -s ~/.local/share/WeChat_Data/.xwechat ~/.xwechat
ln -s ~/.local/share/WeChat_Data/xwechat_files ~/Documents/xwechat_files
```

Without a `~/Documents` folder, the second link belongs at `~/xwechat_files`. If the link is in the wrong place, WeChat creates an empty data folder. The old history is not lost: fix the link and restart.

### Candidate window too small

fcitx5 draws the candidate window of XWayland apps at 96 DPI, which is small on HiDPI screens. In `~/.config/fcitx5/conf/classicui.conf`, multiply the font size by the monitor scale and divide the Wayland DPI by it, so Wayland apps stay the same. For scale 1.6 and font size 10:

```ini
Font="Sans 16"
ForceWaylandDPI=60
```

Then restart fcitx5, or run:

```sh
busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 ReloadAddonConfig s classicui
```

## Tested with

Arch Linux, December 2026: Hyprland 0.57.2, xdg-desktop-portal 1.22.2, xdg-desktop-portal-hyprland 1.5.0, `wemeet-bin` 3.26.10.401, `linuxqq-appimage` 3.2.36, `wechat-bin` 4.1.13.26, fcitx5 5.1.25.

- **WeChat**: display, Chinese input and sending a file from outside the home folder were tested in the real app.
- **Tencent Meeting**: tested with the same call order against an isolated portal, not yet confirmed in a real meeting.
- **QQ**: the hook was tested with `qq/test.sh` and the bridge with an image copied in QQ, not yet confirmed end to end in a logged-in QQ.

Other versions and packages are untested. Issues with your results are welcome.

## License

[MIT](LICENSE). Not affiliated with Tencent. This repository contains no Tencent code or files.
