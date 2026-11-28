#include <QCoreApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalSocket>
#include <QStandardPaths>
#include <QTextStream>

namespace {
void printUsage()
{
    QTextStream out(stdout);
    out << "Usage: islandctl <command> [options]\n\n"
        << "Commands:\n"
        << "  toggle                     Toggle workbench expanded/collapsed\n"
        << "  show                       Expand workbench\n"
        << "  hide                       Collapse workbench\n"
        << "  page <id>                  Switch active page (e.g. home, focus)\n"
        << "  scale <0.75..1.35>         Set overall UI display scale\n"
        << "  width <full|auto|custom> [px]  Set width mode (and optional custom px)\n"
        << "  reload                     Hot-reload all QML widgets\n"
        << "  push [options]             Push a Live Activity / Toast banner\n"
        << "    --id <id>                Activity id\n"
        << "    --title <text>           Title text\n"
        << "    --body <text>            Subtitle / body text\n"
        << "    --progress <0.0..1.0>    Progress bar value\n"
        << "    --ttl <ms>               Auto-dismiss milliseconds (default 3500)\n"
        << "    --icon <glyph>           Icon text/glyph\n"
        << "  status                     Print shell status and memory usage\n"
        << "  trim                       Trigger GC + malloc_trim memory reclamation\n"
        << "  quit                       Stop future-island daemon\n";
}
} // namespace

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    const QStringList args = app.arguments();
    if (args.size() < 2 || args.at(1) == QLatin1String("--help") || args.at(1) == QLatin1String("-h")) {
        printUsage();
        return args.size() < 2 ? 1 : 0;
    }

    const QString cmd = args.at(1);
    QJsonObject req;
    req.insert(QStringLiteral("cmd"), cmd);

    if (cmd == QLatin1String("page")) {
        if (args.size() < 3) {
            QTextStream(stderr) << "Missing <id> for 'page' command\n";
            return 1;
        }
        req.insert(QStringLiteral("page"), args.at(2));
    } else if (cmd == QLatin1String("scale")) {
        if (args.size() < 3) {
            QTextStream(stderr) << "Missing <0.75..1.35> for 'scale' command\n";
            return 1;
        }
        bool ok = false;
        const double v = args.at(2).toDouble(&ok);
        if (!ok) {
            QTextStream(stderr) << "Invalid scale value: " << args.at(2) << "\n";
            return 1;
        }
        req.insert(QStringLiteral("value"), v);
    } else if (cmd == QLatin1String("width")) {
        if (args.size() < 3) {
            QTextStream(stderr) << "Missing <full|auto|custom> for 'width' command\n";
            return 1;
        }
        req.insert(QStringLiteral("mode"), args.at(2));
        if (args.size() >= 4) {
            bool ok = false;
            const int px = args.at(3).toInt(&ok);
            if (ok) {
                req.insert(QStringLiteral("px"), px);
            }
        }
    } else if (cmd == QLatin1String("push")) {
        for (int i = 2; i < args.size(); ++i) {
            const QString &flag = args.at(i);
            auto nextVal = [&]() -> QString {
                return (i + 1 < args.size()) ? args.at(++i) : QString();
            };
            if (flag == QLatin1String("--id")) {
                req.insert(QStringLiteral("id"), nextVal());
            } else if (flag == QLatin1String("--title")) {
                req.insert(QStringLiteral("title"), nextVal());
            } else if (flag == QLatin1String("--body")) {
                req.insert(QStringLiteral("body"), nextVal());
            } else if (flag == QLatin1String("--progress")) {
                bool ok = false;
                const double p = nextVal().toDouble(&ok);
                if (ok) {
                    req.insert(QStringLiteral("progress"), p);
                }
            } else if (flag == QLatin1String("--ttl")) {
                bool ok = false;
                const int ttl = nextVal().toInt(&ok);
                if (ok) {
                    req.insert(QStringLiteral("ttl"), ttl);
                }
            } else if (flag == QLatin1String("--icon")) {
                req.insert(QStringLiteral("icon"), nextVal());
            }
        }
    }

    QString runtimeDir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (runtimeDir.isEmpty()) {
        runtimeDir = QStringLiteral("/tmp");
    }
    const QString socketPath = runtimeDir + QStringLiteral("/future-island.sock");

    QLocalSocket socket;
    socket.connectToServer(socketPath);
    if (!socket.waitForConnected(1500)) {
        QTextStream(stderr) << "Failed to connect to future-island (" << socketPath << "): "
                            << socket.errorString() << "\n";
        return 1;
    }

    socket.write(QJsonDocument(req).toJson(QJsonDocument::Compact) + '\n');
    socket.flush();

    if (!socket.waitForReadyRead(3000)) {
        QTextStream(stderr) << "Timed out waiting for response from future-island\n";
        return 1;
    }

    const QByteArray respBytes = socket.readLine().trimmed();
    QTextStream(stdout) << QString::fromUtf8(respBytes) << "\n";

    const QJsonDocument respDoc = QJsonDocument::fromJson(respBytes);
    if (respDoc.isObject() && !respDoc.object().value(QStringLiteral("ok")).toBool(true)) {
        return 1;
    }
    return 0;
}
