// QQ's native module (wrapper.node) copies through X11 even when its window is a Wayland one.
// Hyprland only forwards the X11 clipboard to Wayland while an X11 window has focus, so nothing
// QQ copies ever arrives. After each copy, start $X11_CLIPBOARD_BRIDGE to forward it.
#define _GNU_SOURCE
#include <X11/Xlib.h>
#include <dlfcn.h>
#include <spawn.h>
#include <stdlib.h>
#include <sys/wait.h>

extern char **environ;

int XSetSelectionOwner(Display *display, Atom selection, Window owner, Time time)
{
    int (*real)(Display *, Atom, Window, Time) = dlsym(RTLD_NEXT, "XSetSelectionOwner");
    int result = real(display, selection, owner, time);

    char *bridge = getenv("X11_CLIPBOARD_BRIDGE");
    if (bridge && owner != None && selection == XInternAtom(display, "CLIPBOARD", False)) {
        XFlush(display); // the bridge must see the new owner
        // "&" hands the bridge to init, so QQ gets no zombie and does not wait for it.
        char *argv[] = {"sh", "-c", "\"$0\" &", bridge, NULL};
        pid_t pid;
        if (posix_spawn(&pid, "/bin/sh", NULL, NULL, argv, environ) == 0)
            waitpid(pid, NULL, 0);
    }
    return result;
}
