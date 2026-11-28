#include "ipc/IpcServer.h"
#include "services/AppService.h"
#include "services/MediaService.h"
#include "services/StoreService.h"
#include "services/SystemService.h"
#include "services/ThemeIconProvider.h"
#include "shell/ShellController.h"
#include "widgets/WidgetRegistry.h"

#include <LayerShellQt/Window>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QIcon>
#include <QLocalSocket>
#include <QPixmapCache>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QScreen>
#include <QStandardPaths>
#include <QThread>

#ifdef __GLIBC__
#include <malloc.h>
#endif

namespace {

void configureAllocatorAndGraphicsEnv()
{
#ifdef __GLIBC__
    // Limit glibc per-thread arenas and return freed pages eagerly to the Linux kernel
    mallopt(M_ARENA_MAX, 2);
    mallopt(M_TRIM_THRESHOLD, 128 * 1024);
    mallopt(M_MMAP_THRESHOLD, 128 * 1024);
#endif

    // On hybrid iGPU + NVIDIA dGPU systems, pin EGL to Mesa so libglvnd does not
    // dlopen libnvidia-gpucomp.so / libnvidia-eglcore.so (~29 MB RSS / ~4 MB Dirty)
    // and never accidentally wakes the discrete NVIDIA GPU.
    if (qEnvironmentVariableIsEmpty("__EGL_VENDOR_LIBRARY_FILENAMES")
        && qEnvironmentVariableIsEmpty("__NV_PRIME_RENDER_OFFLOAD")) {
        constexpr auto kMesaEglVendor = "/usr/share/glvnd/egl_vendor.d/50_mesa.json";
        if (QFile::exists(QString::fromLatin1(kMesaEglVendor))) {
            bool hasMesaIgpu = false;
            const QDir drmDir(QStringLiteral("/sys/class/drm"));
            const QStringList cards = drmDir.entryList({QStringLiteral("card[0-9]")}, QDir::Dirs, QDir::Name);
            for (const QString &card : cards) {
                QFile ueventFile(drmDir.filePath(card) + QStringLiteral("/device/uevent"));
                if (ueventFile.open(QIODevice::ReadOnly)) {
                    const QByteArray data = ueventFile.readAll();
                    if (data.contains("DRIVER=i915") || data.contains("DRIVER=xe") || data.contains("DRIVER=amdgpu")) {
                        hasMesaIgpu = true;
                        break;
                    }
                }
            }
            if (hasMesaIgpu) {
                qputenv("__EGL_VENDOR_LIBRARY_FILENAMES", kMesaEglVendor);
            }
        }
    }
}

} // namespace

int main(int argc, char *argv[])
{
    configureAllocatorAndGraphicsEnv();

    QGuiApplication::setApplicationName(QStringLiteral("future-island"));
    QGuiApplication::setApplicationVersion(QStringLiteral("0.1.0"));
    QGuiApplication::setOrganizationName(QStringLiteral("future-groups"));

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    QPixmapCache::setCacheLimit(2048);
    if (QIcon::themeName().isEmpty()) {
        QIcon::setThemeName(QStringLiteral("Papirus"));
    }

    // Single-instance guard over runtime IPC socket
    QString runtimeDir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (runtimeDir.isEmpty()) {
        runtimeDir = QStringLiteral("/tmp");
    }
    const QString socketPath = runtimeDir + QStringLiteral("/future-island.sock");
    const bool replaceExisting = app.arguments().contains(QStringLiteral("--replace"));

    {
        QLocalSocket probe;
        probe.connectToServer(socketPath);
        if (probe.waitForConnected(150)) {
            if (replaceExisting) {
                probe.write("{\"cmd\":\"quit\"}\n");
                probe.flush();
                probe.waitForReadyRead(300);
                probe.disconnectFromServer();
                for (int i = 0; i < 16; ++i) {
                    if (!QFile::exists(socketPath)) {
                        break;
                    }
                    QThread::msleep(50);
                }
            } else {
                probe.write("{\"cmd\":\"toggle\"}\n");
                probe.flush();
                probe.waitForReadyRead(500);
                probe.disconnectFromServer();
                return 0;
            }
        }
    }

    StoreService store;
    SystemService sys;
    MediaService media;
    AppService apps(&store);
    WidgetRegistry widgets(&store);
    ShellController shell(&store);
    IpcServer ipc(&shell, &widgets);

    QQmlApplicationEngine engine;
    widgets.attachEngine(&engine);
    engine.addImageProvider(QStringLiteral("theme"), new ThemeIconProvider());

    engine.rootContext()->setContextProperty(QStringLiteral("store"), &store);
    engine.rootContext()->setContextProperty(QStringLiteral("sys"), &sys);
    engine.rootContext()->setContextProperty(QStringLiteral("media"), &media);
    engine.rootContext()->setContextProperty(QStringLiteral("apps"), &apps);
    engine.rootContext()->setContextProperty(QStringLiteral("widgets"), &widgets);
    engine.rootContext()->setContextProperty(QStringLiteral("shell"), &shell);

    QObject::connect(&shell, &ShellController::expandedChanged, &sys, [&shell, &sys]() {
        sys.setActive(shell.expanded());
    });
    sys.setActive(shell.expanded());

    engine.loadFromModule(QStringLiteral("FutureIsland"), QStringLiteral("Main"));
    if (engine.rootObjects().isEmpty()) {
        qCritical() << "[main] Failed to load FutureIsland/Main.qml";
        return 1;
    }

    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    if (!window) {
        qCritical() << "[main] Root QML object is not a QQuickWindow";
        return 1;
    }

    window->setColor(Qt::transparent);
    window->setFlags(Qt::FramelessWindowHint);
    window->setPersistentGraphics(false);
    window->setPersistentSceneGraph(false);

    if (QScreen *initialScreen = shell.preferredInitialScreen()) {
        window->setScreen(initialScreen);
    }

    if (auto *ls = LayerShellQt::Window::get(window)) {
        ls->setLayer(LayerShellQt::Window::LayerOverlay);
        ls->setAnchors(LayerShellQt::Window::AnchorTop);
        ls->setExclusiveZone(0);
        ls->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
        ls->setActivateOnShow(false);
        ls->setScope(QStringLiteral("future-island"));
        if (QScreen *initialScreen = shell.preferredInitialScreen()) {
            ls->setScreen(initialScreen);
        }
    } else {
        qWarning() << "[main] LayerShellQt::Window::get(window) returned nullptr";
    }

    shell.attachWindow(window, &engine);
    window->show();

    return app.exec();
}
