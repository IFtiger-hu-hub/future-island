#pragma once

#include <QObject>
#include <QVariantList>
#include <QVector>

class StoreService;

class AppService : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList dockApps READ dockApps NOTIFY dockAppsChanged)
    Q_PROPERTY(int totalApps READ totalApps CONSTANT)

public:
    explicit AppService(StoreService *store, QObject *parent = nullptr);

    QVariantList dockApps() const { return m_dockApps; }
    int totalApps() const { return m_apps.size(); }

    Q_INVOKABLE QVariantList searchApps(const QString &query, int limit = 16) const;
    Q_INVOKABLE void launchApp(const QString &execLine, bool inTerminal = false);
    Q_INVOKABLE void toggleDockPin(const QString &desktopId);
    Q_INVOKABLE bool isDockPinned(const QString &desktopId) const;

Q_SIGNALS:
    void dockAppsChanged();

private:
    struct AppEntry {
        QString id;
        QString name;
        QString genericName;
        QString icon;
        QString exec;
        bool terminal = false;
    };

    void scanDesktopEntries();
    void rebuildDockApps();
    static AppEntry parseDesktopFile(const QString &filePath, const QString &desktopId);
    static QString cleanExecLine(const QString &raw);

    StoreService *m_store = nullptr;
    QVector<AppEntry> m_apps;
    QStringList m_dockIds;
    QVariantList m_dockApps;
};
