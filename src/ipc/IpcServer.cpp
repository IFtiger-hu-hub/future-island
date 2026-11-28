#include "IpcServer.h"

#include "shell/ShellController.h"
#include "widgets/WidgetRegistry.h"

#include <QCoreApplication>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalSocket>
#include <QStandardPaths>
#include <QTimer>
#include <unistd.h>

IpcServer::IpcServer(ShellController *shell, WidgetRegistry *widgets, QObject *parent)
    : QObject(parent)
    , m_shell(shell)
    , m_widgets(widgets)
{
    QString runtimeDir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (runtimeDir.isEmpty()) {
        runtimeDir = QStringLiteral("/tmp");
    }
    m_socketPath = runtimeDir + QStringLiteral("/future-island.sock");

    QLocalServer::removeServer(m_socketPath);
    if (m_server.listen(m_socketPath)) {
        connect(&m_server, &QLocalServer::newConnection, this, &IpcServer::onNewConnection);
    } else {
        qWarning() << "[IpcServer] Failed to listen on" << m_socketPath << m_server.errorString();
    }
}

IpcServer::~IpcServer()
{
    m_server.close();
    QFile::remove(m_socketPath);
}

void IpcServer::onNewConnection()
{
    while (QLocalSocket *socket = m_server.nextPendingConnection()) {
        connect(socket, &QLocalSocket::readyRead, this, [this, socket]() {
            processSocket(socket);
        });
        connect(socket, &QLocalSocket::disconnected, socket, &QObject::deleteLater);
    }
}

void IpcServer::processSocket(QLocalSocket *socket)
{
    if (!socket || !socket->canReadLine()) {
        return;
    }
    const QByteArray line = socket->readLine().trimmed();
    QJsonParseError err{};
    const QJsonDocument doc = QJsonDocument::fromJson(line, &err);

    QJsonObject resp;
    if (err.error != QJsonParseError::NoError || !doc.isObject()) {
        resp.insert(QStringLiteral("ok"), false);
        resp.insert(QStringLiteral("error"), QStringLiteral("invalid_json"));
    } else {
        resp = handleCommand(doc.object());
    }

    socket->write(QJsonDocument(resp).toJson(QJsonDocument::Compact) + '\n');
    socket->flush();
    socket->disconnectFromServer();
}

QJsonObject IpcServer::handleCommand(const QJsonObject &req)
{
    const QString cmd = req.value(QStringLiteral("cmd")).toString();
    QJsonObject resp;
    resp.insert(QStringLiteral("ok"), true);

    if (cmd == QLatin1String("toggle")) {
        m_shell->toggle();
    } else if (cmd == QLatin1String("show")) {
        m_shell->show();
    } else if (cmd == QLatin1String("hide")) {
        m_shell->hide();
    } else if (cmd == QLatin1String("page")) {
        const QString page = req.value(QStringLiteral("page")).toString();
        m_shell->setActivePage(page);
        if (req.value(QStringLiteral("show")).toBool(true)) {
            m_shell->show();
        }
    } else if (cmd == QLatin1String("reload")) {
        m_widgets->reloadAll();
    } else if (cmd == QLatin1String("push")) {
        QVariantMap payload = req.toVariantMap();
        payload.remove(QStringLiteral("cmd"));
        m_shell->pushToast(payload);
    } else if (cmd == QLatin1String("scale")) {
        if (req.contains(QStringLiteral("value"))) {
            m_shell->setUiScale(req.value(QStringLiteral("value")).toDouble(1.0));
        }
        resp.insert(QStringLiteral("uiScale"), m_shell->uiScale());
        return resp;
    } else if (cmd == QLatin1String("width")) {
        const QString mode = req.value(QStringLiteral("mode")).toString();
        if (req.contains(QStringLiteral("px"))) {
            const int px = req.value(QStringLiteral("px")).toInt();
            if (mode.isEmpty() || mode == QLatin1String("custom")) {
                m_shell->setCustomWidthMode(px);
            } else {
                m_shell->setCustomWidth(px);
                m_shell->setWidthMode(mode);
            }
        } else if (!mode.isEmpty()) {
            m_shell->setWidthMode(mode);
        }
        resp.insert(QStringLiteral("widthMode"), m_shell->widthMode());
        resp.insert(QStringLiteral("customWidth"), m_shell->customWidth());
        return resp;
    } else if (cmd == QLatin1String("trim")) {
        m_shell->trimMemory();
        resp.insert(QStringLiteral("rssMb"), m_shell->rssMb());
        resp.insert(QStringLiteral("pssMb"), m_shell->pssMb());
        resp.insert(QStringLiteral("privateMb"), m_shell->privateMb());
        return resp;
    } else if (cmd == QLatin1String("status")) {
        const QRect maskBounds = m_shell->inputMaskBounds();
        resp.insert(QStringLiteral("expanded"), m_shell->expanded());
        resp.insert(QStringLiteral("activePage"), m_shell->activePage());
        resp.insert(QStringLiteral("screen"), m_shell->screenName());
        resp.insert(QStringLiteral("screenWidth"), m_shell->screenWidth());
        resp.insert(QStringLiteral("screenHeight"), m_shell->screenHeight());
        resp.insert(QStringLiteral("uiScale"), m_shell->uiScale());
        resp.insert(QStringLiteral("widthMode"), m_shell->widthMode());
        resp.insert(QStringLiteral("customWidth"), m_shell->customWidth());
        resp.insert(QStringLiteral("widgetCount"), m_widgets->allWidgets().size());
        resp.insert(QStringLiteral("rssMb"), m_shell->refreshMemoryStats());
        resp.insert(QStringLiteral("pssMb"), m_shell->pssMb());
        resp.insert(QStringLiteral("privateMb"), m_shell->privateMb());
        resp.insert(QStringLiteral("blurAvailable"), m_shell->blurAvailable());
        resp.insert(QStringLiteral("maskWidth"), maskBounds.width());
        resp.insert(QStringLiteral("maskHeight"), maskBounds.height());
        return resp;
    } else if (cmd == QLatin1String("quit")) {
        QTimer::singleShot(30, qApp, &QCoreApplication::quit);
        return resp;
    } else {
        resp.insert(QStringLiteral("ok"), false);
        resp.insert(QStringLiteral("error"), QStringLiteral("unknown_command"));
        return resp;
    }

    resp.insert(QStringLiteral("expanded"), m_shell->expanded());
    resp.insert(QStringLiteral("activePage"), m_shell->activePage());
    return resp;
}
