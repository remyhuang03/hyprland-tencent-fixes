// Tencent Meeting calls ScreenCast.Start right after SelectSources, without waiting for its
// Response. xdg-desktop-portal-hyprland shows its picker during SelectSources, so that Start
// is rejected with "Sources not selected" and sharing fails. Retry until a source is picked.
// Cancelling the picker closes the session, which changes the error and ends the loop.
// Built with QT_NO_VERSION_TAGGING so every Qt symbol stays lazy: sh and bwrap can preload this
// without Qt.
#include <QtDBus/QDBusConnection>
#include <QtDBus/QDBusMessage>
#include <dlfcn.h>
#include <unistd.h>

QDBusMessage QDBusConnection::call(const QDBusMessage &msg, QDBus::CallMode mode, int timeout) const
{
    using Call = QDBusMessage (*)(const QDBusConnection *, const QDBusMessage &, QDBus::CallMode, int);
    static const Call real = reinterpret_cast<Call>(
        dlsym(RTLD_NEXT, "_ZNK15QDBusConnection4callERK12QDBusMessageN5QDBus8CallModeEi"));

    QDBusMessage reply = real(this, msg, mode, timeout);
    if (msg.member() == QLatin1String("Start")
        && msg.interface() == QLatin1String("org.freedesktop.portal.ScreenCast")) {
        while (reply.type() == QDBusMessage::ErrorMessage
               && reply.errorMessage().contains(QLatin1String("Sources not selected"))) {
            usleep(100 * 1000);
            reply = real(this, msg, mode, timeout);
        }
    }
    return reply;
}
