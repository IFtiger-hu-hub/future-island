#include "AppService.h"

#include "StoreService.h"

#include <QDir>
#include <QFile>
#include <QProcess>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QTextStream>
#include <algorithm>

AppService::AppService(StoreService *store, QObject *parent)
    : QObject(parent)
    , m_store(store)
{
    scanDesktopEntries();

    const QVariant saved = m_store->configValue(QStringLiteral("dockDesktopIds"));
    if (saved.isValid() && !saved.toStringList().isEmpty()) {
        m_dockIds = saved.toStringList();
    } else {
        const QStringList candidates = {
            QStringLiteral("org.kde.dolphin.desktop"),
            QStringLiteral("google-chrome.desktop"),
            QStringLiteral("firefox.desktop"),
            QStringLiteral("chromium-browser.desktop"),
            QStringLiteral("org.kde.konsole.desktop"),
            QStringLiteral("md.obsidian.Obsidian.desktop"),
            QStringLiteral("org.kde.kate.desktop"),
            QStringLiteral("org.kde.spectacle.desktop"),
            QStringLiteral("org.kde.gwenview.desktop"),
            QStringLiteral("wechat.desktop"),
            QStringLiteral("org.telegram.desktop.desktop"),
            QStringLiteral("vlc.desktop"),
            QStringLiteral("systemsettings.desktop")
        };

        QSet<QString> availableIds;
        for (const auto &app : m_apps) {
            availableIds.insert(app.id);
        }
        for (const QString &cand : candidates) {
            if (availableIds.contains(cand)) {
                m_dockIds.append(cand);
                if (m_dockIds.size() >= 9) {
                    break;
                }
            }
        }
        if (m_dockIds.isEmpty()) {
            for (int i = 0; i < qMin(8, m_apps.size()); ++i) {
                m_dockIds.append(m_apps.at(i).id);
            }
        }
    }

    rebuildDockApps();
}

void AppService::scanDesktopEntries()
{
    QStringList dirs;
    const QString homeApps = QStandardPaths::writableLocation(QStandardPaths::ApplicationsLocation);
    if (!homeApps.isEmpty()) {
        dirs.append(homeApps);
    }
    dirs.append(QStringLiteral("/usr/share/applications"));
    dirs.append(QStringLiteral("/usr/local/share/applications"));
    dirs.append(QStringLiteral("/var/lib/flatpak/exports/share/applications"));

    QSet<QString> seenIds;
    for (const QString &dirPath : dirs) {
        QDir dir(dirPath);
        if (!dir.exists()) {
            continue;
        }
        const QStringList files = dir.entryList({QStringLiteral("*.desktop")}, QDir::Files);
        for (const QString &fileName : files) {
            if (seenIds.contains(fileName)) {
                continue;
            }
            const AppEntry entry = parseDesktopFile(dir.filePath(fileName), fileName);
            if (!entry.name.isEmpty() && !entry.exec.isEmpty()) {
                seenIds.insert(fileName);
                m_apps.append(entry);
            }
        }
    }

    std::sort(m_apps.begin(), m_apps.end(), [](const AppEntry &a, const AppEntry &b) {
        return a.name.localeAwareCompare(b.name) < 0;
    });
}

AppService::AppEntry AppService::parseDesktopFile(const QString &filePath, const QString &desktopId)
{
    QFile file(filePath);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return {};
    }

    AppEntry entry;
    entry.id = desktopId;

    QString nameDefault;
    QString nameZh;
    QString type;
    bool inDesktopEntry = false;
    bool noDisplay = false;
    bool hidden = false;

    QTextStream in(&file);
    while (!in.atEnd()) {
        const QString line = in.readLine().trimmed();
        if (line.isEmpty() || line.startsWith(QLatin1Char('#'))) {
            continue;
        }
        if (line.startsWith(QLatin1Char('['))) {
            inDesktopEntry = (line == QLatin1String("[Desktop Entry]"));
            continue;
        }
        if (!inDesktopEntry) {
            continue;
        }
        const int eq = line.indexOf(QLatin1Char('='));
        if (eq <= 0) {
            continue;
        }
        const QString key = line.left(eq).trimmed();
        const QString val = line.mid(eq + 1).trimmed();

        if (key == QLatin1String("Type")) {
            type = val;
        } else if (key == QLatin1String("NoDisplay")) {
            noDisplay = (val.compare(QLatin1String("true"), Qt::CaseInsensitive) == 0);
        } else if (key == QLatin1String("Hidden")) {
            hidden = (val.compare(QLatin1String("true"), Qt::CaseInsensitive) == 0);
        } else if (key == QLatin1String("Name")) {
            nameDefault = val;
        } else if (key == QLatin1String("Name[zh_CN]")) {
            nameZh = val;
        } else if (key == QLatin1String("GenericName") && entry.genericName.isEmpty()) {
            entry.genericName = val;
        } else if (key == QLatin1String("Icon")) {
            entry.icon = val;
        } else if (key == QLatin1String("Exec")) {
            entry.exec = val;
        } else if (key == QLatin1String("Terminal")) {
            entry.terminal = (val.compare(QLatin1String("true"), Qt::CaseInsensitive) == 0);
        }
    }

    if (type != QLatin1String("Application") || noDisplay || hidden) {
        return {};
    }
    entry.name = !nameZh.isEmpty() ? nameZh : nameDefault;
    if (entry.icon.isEmpty()) {
        entry.icon = QStringLiteral("application-x-executable");
    }
    return entry;
}

void AppService::rebuildDockApps()
{
    QVariantList list;
    for (const QString &id : m_dockIds) {
        for (const auto &app : m_apps) {
            if (app.id == id) {
                QVariantMap m;
                m.insert(QStringLiteral("id"), app.id);
                m.insert(QStringLiteral("name"), app.name);
                m.insert(QStringLiteral("icon"), app.icon);
                m.insert(QStringLiteral("exec"), app.exec);
                m.insert(QStringLiteral("terminal"), app.terminal);
                list.append(m);
                break;
            }
        }
    }
    m_dockApps = list;
    Q_EMIT dockAppsChanged();
}

QVariantList AppService::searchApps(const QString &query, int limit) const
{
    const QString q = query.trimmed();
    QVariantList results;
    for (const auto &app : m_apps) {
        if (!q.isEmpty()) {
            const bool match = app.name.contains(q, Qt::CaseInsensitive) ||
                               app.id.contains(q, Qt::CaseInsensitive) ||
                               app.genericName.contains(q, Qt::CaseInsensitive) ||
                               app.exec.contains(q, Qt::CaseInsensitive);
            if (!match) {
                continue;
            }
        }
        QVariantMap m;
        m.insert(QStringLiteral("id"), app.id);
        m.insert(QStringLiteral("name"), app.name);
        m.insert(QStringLiteral("icon"), app.icon);
        m.insert(QStringLiteral("exec"), app.exec);
        m.insert(QStringLiteral("terminal"), app.terminal);
        m.insert(QStringLiteral("pinned"), m_dockIds.contains(app.id));
        results.append(m);
        if (results.size() >= limit) {
            break;
        }
    }
    return results;
}

QString AppService::cleanExecLine(const QString &raw)
{
    QString cleaned = raw;
    static const QRegularExpression fieldCodes(QStringLiteral("%[fFuUdDnNickvm]"));
    cleaned.replace(fieldCodes, QString());
    return cleaned.trimmed();
}

void AppService::launchApp(const QString &execLine, bool inTerminal)
{
    const QString cleaned = cleanExecLine(execLine);
    if (cleaned.isEmpty()) {
        return;
    }
    QStringList args = QProcess::splitCommand(cleaned);
    if (args.isEmpty()) {
        return;
    }
    if (inTerminal) {
        args.prepend(QStringLiteral("-e"));
        QProcess::startDetached(QStringLiteral("konsole"), args);
        return;
    }
    const QString program = args.takeFirst();
    QProcess::startDetached(program, args);
}

bool AppService::isDockPinned(const QString &desktopId) const
{
    return m_dockIds.contains(desktopId);
}

void AppService::toggleDockPin(const QString &desktopId)
{
    if (m_dockIds.contains(desktopId)) {
        m_dockIds.removeAll(desktopId);
    } else {
        m_dockIds.append(desktopId);
    }
    m_store->setConfigValue(QStringLiteral("dockDesktopIds"), m_dockIds);
    rebuildDockApps();
}
