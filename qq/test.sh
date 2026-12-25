#!/bin/sh
# Checks the hook and the bridge without QQ. xclip stands in for it: an X11 client without focus.
# Run inside Hyprland after installing. Replaces your clipboard.
set -eu
dir="$HOME/.local/share/hyprland-tencent-fixes/qq"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

copy() { # <type> <file>
    wl-copy reset
    X11_CLIPBOARD_BRIDGE="$dir/x11-to-wayland-clipboard" LD_PRELOAD="$dir/clipboard_hook.so" \
        xclip -selection clipboard -t "$1" -i "$2" >/dev/null 2>&1
    sleep 1
}
check() { if [ "$2" = "$3" ]; then echo "ok: $1"; else echo "FAIL: $1: got '$2'"; exit 1; fi; }

printf '剪贴板' > "$tmp/text"
copy UTF8_STRING "$tmp/text"
check text "$(wl-paste -n)" '剪贴板'

printf 'copy\nfile:///tmp/a%%20b.pdf' > "$tmp/files"
copy x-special/gnome-copied-files "$tmp/files"
check file "$(wl-paste -n -t text/uri-list)" 'file:///tmp/a%20b.pdf'

magick -size 8x8 xc:red "jpeg:$tmp/image"
copy image/png "$tmp/image"
wl-paste -t image/png > "$tmp/out"
check "jpeg becomes png" "$(file -b --mime-type "$tmp/out")" image/png
