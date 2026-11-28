#include "WidgetRegistry.h"

#include "services/StoreService.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlEngine>
#include <QSet>
#include <QStandardPaths>
#include <QUrl>
#include <algorithm>

WidgetRegistry::WidgetRegistry(StoreService *store, QObject *parent)
    : QObject(parent)
    , m_store(store)
{
    const QString sourceWidgets = QStringLiteral(FUTURE_ISLAND_DEFAULT_WIDGETS_DIR);
    const QString localWidgets = QCoreApplication::applicationDirPath() + QStringLiteral("/widgets");
    const QString installWidgets = QStringLiteral(FUTURE_ISLAND_INSTALL_WIDGETS_DIR);
    if (QDir(sourceWidgets).exists()) {
        m_builtinWidgetsDir = sourceWidgets;
    } else if (QDir(localWidgets).exists()) {
        m_builtinWidgetsDir = localWidgets;
    } else if (QDir(installWidgets).exists()) {
        m_builtinWidgetsDir = installWidgets;
    } else {
        m_builtinWidgetsDir = QStandardPaths::locate(
            QStandardPaths::GenericDataLocation,
            QStringLiteral("future-island/widgets"),
            QStandardPaths::LocateDirectory);
    }
    m_userWidgetsDir = m_store->configDir() + QStringLiteral("/widgets");
    QDir().mkpath(m_userWidgetsDir);

    m_debounceTimer.setSingleShot(true);
    m_debounceTimer.setInterval(120);
    connect(&m_debounceTimer, &QTimer::timeout, this, &WidgetRegistry::reloadAll);

    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this](const QString &) {
        m_debounceTimer.start();
    });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this](const QString &) {
        m_debounceTimer.start();
    });

    scan();
}

void WidgetRegistry::reloadAll()
{
    if (m_engine) {
        m_engine->clearComponentCache();
    }
    scan();
    ++m_reloadToken;
    Q_EMIT widgetsChanged();
    Q_EMIT reloadTokenChanged();
}

void WidgetRegistry::scan()
{
    QMap<QString, QVariantMap> byId;
    scanDirectory(m_builtinWidgetsDir, false, byId);
    scanDirectory(m_userWidgetsDir, true, byId);

    const QStringList disabledList = m_store->configValue(QStringLiteral("disabledWidgets")).toStringList();
    const QSet<QString> disabledSet(disabledList.cbegin(), disabledList.cend());

    QList<QVariantMap> list = byId.values();
    for (QVariantMap &item : list) {
        const QString id = item.value(QStringLiteral("id")).toString();
        const bool manifestEnabled = item.value(QStringLiteral("manifestEnabled"), true).toBool();
        item.insert(QStringLiteral("enabled"), manifestEnabled && !disabledSet.contains(id));
    }

    std::sort(list.begin(), list.end(), [](const QVariantMap &a, const QVariantMap &b) {
        const int oa = a.value(QStringLiteral("order")).toInt();
        const int ob = b.value(QStringLiteral("order")).toInt();
        if (oa != ob) {
            return oa < ob;
        }
        return a.value(QStringLiteral("id")).toString() < b.value(QStringLiteral("id")).toString();
    });

    m_widgets.clear();
    m_widgets.reserve(list.size());
    for (const auto &item : list) {
        m_widgets.append(item);
    }

    // Build workspace pages list (always keep home & focus, then append any user-defined pages)
    QStringList pageOrder = {QStringLiteral("home"), QStringLiteral("focus")};
    for (const auto &item : list) {
        const QString p = item.value(QStringLiteral("page")).toString();
        if (!p.isEmpty() && !pageOrder.contains(p)) {
            pageOrder.append(p);
        }
    }

    auto pageMeta = [](const QString &pageId) -> QVariantMap {
        if (pageId == QLatin1String("home")) {
            return {{QStringLiteral("id"), pageId},
                    {QStringLiteral("label"), QStringLiteral("工作台")},
                    {QStringLiteral("glyph"), QStringLiteral("⊞")}};
        }
        if (pageId == QLatin1String("focus")) {
            return {{QStringLiteral("id"), pageId},
                    {QStringLiteral("label"), QStringLiteral("专注")},
                    {QStringLiteral("glyph"), QStringLiteral("⏱")}};
        }
        return {{QStringLiteral("id"), pageId},
                {QStringLiteral("label"), pageId},
                {QStringLiteral("glyph"), pageId.left(1).toUpper()}};
    };

    m_pages.clear();
    for (const QString &p : pageOrder) {
        m_pages.append(pageMeta(p));
    }

    // Update filesystem watches
    QStringList watchDirs;
    QStringList watchFiles;
    if (QDir(m_builtinWidgetsDir).exists()) {
        watchDirs.append(m_builtinWidgetsDir);
    }
    if (QDir(m_userWidgetsDir).exists()) {
        watchDirs.append(m_userWidgetsDir);
    }
    for (const auto &item : list) {
        const QString dir = item.value(QStringLiteral("dirPath")).toString();
        if (!dir.isEmpty()) {
            watchDirs.append(dir);
            const QString manifestPath = dir + QStringLiteral("/manifest.json");
            if (QFileInfo::exists(manifestPath)) {
                watchFiles.append(manifestPath);
            }
            const QStringList qmls = QDir(dir).entryList({QStringLiteral("*.qml")}, QDir::Files);
            for (const QString &q : qmls) {
                watchFiles.append(dir + QLatin1Char('/') + q);
            }
        }
    }
    updateWatches(watchDirs, watchFiles);
}

void WidgetRegistry::scanDirectory(const QString &rootDir, bool isUserOverride, QMap<QString, QVariantMap> &byId)
{
    QDir root(rootDir);
    if (!root.exists()) {
        return;
    }
    const QStringList subdirs = root.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    for (const QString &sub : subdirs) {
        const QString pluginDir = root.filePath(sub);
        const QString manifestPath = pluginDir + QStringLiteral("/manifest.json");
        if (!QFileInfo::exists(manifestPath)) {
            continue;
        }
        QFile mf(manifestPath);
        if (!mf.open(QIODevice::ReadOnly)) {
            continue;
        }
        const QJsonDocument doc = QJsonDocument::fromJson(mf.readAll());
        if (!doc.isObject()) {
            continue;
        }
        const QJsonObject obj = doc.object();
        const QString id = obj.value(QStringLiteral("id")).toString(sub).trimmed();
        const QString entry = obj.value(QStringLiteral("entry")).toString(QStringLiteral("Widget.qml")).trimmed();
        const QString entryPath = pluginDir + QLatin1Char('/') + entry;
        if (id.isEmpty() || !QFileInfo::exists(entryPath)) {
            continue;
        }

        QVariantMap map;
        map.insert(QStringLiteral("id"), id);
        map.insert(QStringLiteral("name"), obj.value(QStringLiteral("name")).toString(id));
        map.insert(QStringLiteral("description"), obj.value(QStringLiteral("description")).toString());
        map.insert(QStringLiteral("icon"), obj.value(QStringLiteral("icon")).toString(QStringLiteral("◈")));
        map.insert(QStringLiteral("page"), obj.value(QStringLiteral("page")).toString(QStringLiteral("home")));
        map.insert(QStringLiteral("order"), obj.value(QStringLiteral("order")).toInt(100));
        map.insert(QStringLiteral("weight"), qBound(0.5, obj.value(QStringLiteral("weight")).toDouble(1.0), 3.0));
        map.insert(QStringLiteral("preferredWidth"), qBound(0, obj.value(QStringLiteral("preferredWidth")).toInt(0), 1200));
        map.insert(QStringLiteral("manifestEnabled"), obj.value(QStringLiteral("enabled")).toBool(true));
        map.insert(QStringLiteral("sourceUrl"), QUrl::fromLocalFile(entryPath).toString());
        map.insert(QStringLiteral("dirPath"), pluginDir);
        map.insert(QStringLiteral("isCustom"), isUserOverride);

        byId.insert(id, map);
    }
}

void WidgetRegistry::updateWatches(const QStringList &dirs, const QStringList &files)
{
    if (!m_watcher.directories().isEmpty()) {
        m_watcher.removePaths(m_watcher.directories());
    }
    if (!m_watcher.files().isEmpty()) {
        m_watcher.removePaths(m_watcher.files());
    }
    if (!dirs.isEmpty()) {
        m_watcher.addPaths(dirs);
    }
    if (!files.isEmpty()) {
        m_watcher.addPaths(files);
    }
}

QVariantList WidgetRegistry::widgetsForPage(const QString &pageId) const
{
    QVariantList result;
    for (const QVariant &v : m_widgets) {
        const QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("enabled")).toBool() &&
            m.value(QStringLiteral("page")).toString() == pageId) {
            result.append(m);
        }
    }
    return result;
}

void WidgetRegistry::setWidgetEnabled(const QString &id, bool enabled)
{
    QStringList disabled = m_store->configValue(QStringLiteral("disabledWidgets")).toStringList();
    if (enabled) {
        disabled.removeAll(id);
    } else if (!disabled.contains(id)) {
        disabled.append(id);
    }
    m_store->setConfigValue(QStringLiteral("disabledWidgets"), disabled);
    scan();
    Q_EMIT widgetsChanged();
}
