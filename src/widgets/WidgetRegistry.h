#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QVariantList>

class QQmlEngine;
class StoreService;

class WidgetRegistry : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList allWidgets READ allWidgets NOTIFY widgetsChanged)
    Q_PROPERTY(QVariantList pages READ pages NOTIFY widgetsChanged)
    Q_PROPERTY(int reloadToken READ reloadToken NOTIFY reloadTokenChanged)
    Q_PROPERTY(QString userWidgetsDir READ userWidgetsDir CONSTANT)

public:
    explicit WidgetRegistry(StoreService *store, QObject *parent = nullptr);

    void attachEngine(QQmlEngine *engine) { m_engine = engine; }

    QVariantList allWidgets() const { return m_widgets; }
    QVariantList pages() const { return m_pages; }
    int reloadToken() const { return m_reloadToken; }
    QString userWidgetsDir() const { return m_userWidgetsDir; }

    Q_INVOKABLE QVariantList widgetsForPage(const QString &pageId) const;
    Q_INVOKABLE void setWidgetEnabled(const QString &id, bool enabled);
    Q_INVOKABLE void reloadAll();

Q_SIGNALS:
    void widgetsChanged();
    void reloadTokenChanged();

private:
    void scan();
    void scanDirectory(const QString &rootDir, bool isUserOverride, QMap<QString, QVariantMap> &byId);
    void updateWatches(const QStringList &dirs, const QStringList &files);

    StoreService *m_store = nullptr;
    QQmlEngine *m_engine = nullptr;
    QString m_builtinWidgetsDir;
    QString m_userWidgetsDir;

    QFileSystemWatcher m_watcher;
    QTimer m_debounceTimer;

    QVariantList m_widgets;
    QVariantList m_pages;
    int m_reloadToken = 0;
};
