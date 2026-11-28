#pragma once

#include <QLocalServer>
#include <QObject>

class QLocalSocket;
class ShellController;
class WidgetRegistry;

class IpcServer : public QObject
{
    Q_OBJECT

public:
    IpcServer(ShellController *shell, WidgetRegistry *widgets, QObject *parent = nullptr);
    ~IpcServer() override;

    QString socketPath() const { return m_socketPath; }

private Q_SLOTS:
    void onNewConnection();

private:
    QJsonObject handleCommand(const QJsonObject &req);
    void processSocket(QLocalSocket *socket);

    ShellController *m_shell = nullptr;
    WidgetRegistry *m_widgets = nullptr;
    QLocalServer m_server;
    QString m_socketPath;
};
