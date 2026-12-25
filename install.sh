#!/bin/sh
# Usage: ./install.sh [wemeet] [qq] [wechat]     default: every app found on this machine
#        ./install.sh --uninstall
# Everything goes under ~/.local. No root, no package files changed.
set -eu
src=$(cd "$(dirname "$0")" && pwd)
lib="$HOME/.local/share/hyprland-tencent-fixes"
bin="$HOME/.local/bin"
apps="$HOME/.local/share/applications"
backup=before-hyprland-tencent-fixes

need() {
    for cmd; do
        command -v "$cmd" >/dev/null || { echo "missing command: $cmd" >&2; exit 1; }
    done
}

# launcher <source> <name>: refuses to replace a launcher that is not ours
launcher() {
    if [ -e "$bin/$2" ] && ! grep -q hyprland-tencent-fixes "$bin/$2"; then
        mv "$bin/$2" "$bin/$2.$backup"
    fi
    { sed 1q "$1"; echo "# Installed by hyprland-tencent-fixes"; sed 1d "$1"; } > "$bin/$2"
    chmod +x "$bin/$2"
}

# desktop <sed script> <file name>...: make the menu entry start our launcher
desktop() {
    script=$1; shift
    for name; do
        from="$apps/$name"
        if [ -e "$from" ]; then
            [ -e "$from.$backup" ] || grep -q "$bin/" "$from" || cp "$from" "$from.$backup"
        else
            from="/usr/share/applications/$name"
            [ -e "$from" ] || continue
        fi
        sed -E "$script" "$from" > "$apps/$name.tmp"
        mv "$apps/$name.tmp" "$apps/$name"
    done
}

install_wemeet() {
    need g++ pkg-config
    mkdir -p "$lib/wemeet"
    # shellcheck disable=SC2046  # pkg-config prints several flags
    g++ -O2 -fPIC -shared -Wl,-z,lazy -DQT_NO_VERSION_TAGGING $(pkg-config --cflags Qt5DBus) \
        "$src/wemeet/portal_fix.cpp" -o "$lib/wemeet/portal_fix.so"
    launcher "$src/wemeet/wemeet" wemeet
    desktop "s#^(Exec=(.* )?)(/usr/bin/)?wemeet( |\$)#\1$bin/wemeet\4#" wemeetapp.desktop
}

install_qq() {
    need gcc xclip wl-copy file
    command -v magick >/dev/null || echo "note: without ImageMagick, copied JPEGs may not paste everywhere"
    mkdir -p "$lib/qq"
    gcc -O2 -fPIC -shared "$src/qq/clipboard_hook.c" -o "$lib/qq/clipboard_hook.so" -lX11
    cp "$src/qq/x11-to-wayland-clipboard" "$lib/qq/"
    chmod +x "$lib/qq/x11-to-wayland-clipboard"
    launcher "$src/qq/linuxqq" linuxqq
    desktop "s#^(Exec=(.* )?)(/usr/bin/)?linuxqq( |\$)#\1$bin/linuxqq\4#" linuxqq.desktop qq.desktop
}

install_wechat() {
    need hyprctl jq
    launcher "$src/wechat/wechat" wechat
    # Drop the sandbox's own menu actions together with its command line.
    desktop "/^\[Desktop Action/,\$d; /^Actions=/d; s#^Exec=.*#Exec=$bin/wechat %u#" \
        com.tencent.wechat.desktop wechat.desktop
}

uninstall() {
    rm -rf "$lib"
    for name in wemeet linuxqq wechat; do
        if [ -e "$bin/$name" ] && grep -q hyprland-tencent-fixes "$bin/$name"; then rm "$bin/$name"; fi
        if [ -e "$bin/$name.$backup" ]; then mv "$bin/$name.$backup" "$bin/$name"; fi
    done
    for name in wemeetapp linuxqq qq com.tencent.wechat wechat; do
        file="$apps/$name.desktop"
        if [ -e "$file.$backup" ]; then
            mv "$file.$backup" "$file"
        elif [ -e "$file" ] && grep -qE "^Exec=(.* )?$bin/(wemeet|linuxqq|wechat) " "$file"; then
            rm "$file"
        fi
    done
    echo "uninstalled"
}

if [ "${1:-}" = --uninstall ]; then uninstall; exit; fi

mkdir -p "$bin" "$apps"
if [ $# -eq 0 ]; then
    [ ! -x /usr/bin/wemeet ] || set -- "$@" wemeet
    [ ! -x /usr/bin/linuxqq ] || set -- "$@" qq
    [ ! -x /opt/wechat/wechat ] || set -- "$@" wechat
fi
for app; do
    case $app in
        wemeet|qq|wechat) "install_$app"; echo "installed: $app (quit it fully, then start it again)" ;;
        *) echo "unknown app: $app" >&2; exit 1 ;;
    esac
done
