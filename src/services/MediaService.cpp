#include "MediaService.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>

namespace {
constexpr auto MPRIS_PREFIX = "org.mpris.MediaPlayer2.";
constexpr auto MPRIS_PATH = "/org/mpris/MediaPlayer2";
constexpr auto MPRIS_PLAYER_IFACE = "org.mpris.MediaPlayer2.Player";
constexpr auto MPRIS_ROOT_IFACE = "org.mpris.MediaPlayer2";
constexpr auto DBUS_PROPS_IFACE = "org.freedesktop.DBus.Properties";

QVariantMap unwrapVariantMap(const QVariant &v)
{
    if (v.canConvert<QVariantMap>()) {
        return v.toMap();
    }
    if (v.canConvert<QDBusArgument>()) {
        QVariantMap map;
        const auto arg = v.value<QDBusArgument>();
        arg >> map;
        return map;
    }
    return {};
}
} // namespace

MprisWatcher::MprisWatcher(QString service, MediaService *owner)
    : QObject(owner)
    , m_service(std::move(service))
    , m_owner(owner)
{
}

void MprisWatcher::onPropertiesChanged(const QString &interface,
                                       const QVariantMap &changed,
                                       const QStringList &invalidated)
{
    Q_UNUSED(invalidated);
    if (m_owner) {
        m_owner->handlePropertiesChanged(m_service, interface, changed);
    }
}

MediaService::MediaService(QObject *parent)
    : QObject(parent)
{
    auto bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        return;
    }

    bus.connect(QStringLiteral("org.freedesktop.DBus"),
                QStringLiteral("/org/freedesktop/DBus"),
                QStringLiteral("org.freedesktop.DBus"),
                QStringLiteral("NameOwnerChanged"),
                this,
                SLOT(onNameOwnerChanged(QString, QString, QString)));

    scanExistingPlayers();
}

void MediaService::scanExistingPlayers()
{
    auto bus = QDBusConnection::sessionBus();
    auto *iface = bus.interface();
    if (!iface) {
        return;
    }
    const QDBusReply<QStringList> reply = iface->registeredServiceNames();
    if (!reply.isValid()) {
        return;
    }
    for (const QString &service : reply.value()) {
        if (service.startsWith(QLatin1String(MPRIS_PREFIX))) {
            registerPlayer(service);
        }
    }
}

void MediaService::onNameOwnerChanged(const QString &name, const QString &oldOwner, const QString &newOwner)
{
    Q_UNUSED(oldOwner);
    if (!name.startsWith(QLatin1String(MPRIS_PREFIX))) {
        return;
    }
    if (newOwner.isEmpty()) {
        unregisterPlayer(name);
    } else {
        registerPlayer(name);
    }
}

void MediaService::registerPlayer(const QString &service)
{
    if (m_players.contains(service)) {
        return;
    }

    PlayerState st;
    st.service = service;
    st.identity = service.mid(static_cast<int>(qstrlen(MPRIS_PREFIX)));
    st.watcher = new MprisWatcher(service, this);
    m_players.insert(service, st);

    auto bus = QDBusConnection::sessionBus();
    bus.connect(service,
                QString::fromLatin1(MPRIS_PATH),
                QString::fromLatin1(DBUS_PROPS_IFACE),
                QStringLiteral("PropertiesChanged"),
                st.watcher,
                SLOT(onPropertiesChanged(QString, QVariantMap, QStringList)));

    fetchPlayerProperties(service);
    recomputeActivePlayer();
}

void MediaService::unregisterPlayer(const QString &service)
{
    auto it = m_players.find(service);
    if (it == m_players.end()) {
        return;
    }
    if (it->watcher) {
        auto bus = QDBusConnection::sessionBus();
        bus.disconnect(service,
                       QString::fromLatin1(MPRIS_PATH),
                       QString::fromLatin1(DBUS_PROPS_IFACE),
                       QStringLiteral("PropertiesChanged"),
                       it->watcher,
                       SLOT(onPropertiesChanged(QString, QVariantMap, QStringList)));
        it->watcher->deleteLater();
    }
    m_players.erase(it);
    recomputeActivePlayer();
}

void MediaService::fetchPlayerProperties(const QString &service)
{
    auto bus = QDBusConnection::sessionBus();

    QDBusMessage playerMsg = QDBusMessage::createMethodCall(
        service,
        QString::fromLatin1(MPRIS_PATH),
        QString::fromLatin1(DBUS_PROPS_IFACE),
        QStringLiteral("GetAll"));
    playerMsg << QString::fromLatin1(MPRIS_PLAYER_IFACE);

    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(playerMsg), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, service](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        QDBusPendingReply<QVariantMap> reply = *w;
        if (!reply.isValid() || !m_players.contains(service)) {
            return;
        }
        applyChangedMap(m_players[service], reply.value());
        recomputeActivePlayer();
    });

    QDBusMessage rootMsg = QDBusMessage::createMethodCall(
        service,
        QString::fromLatin1(MPRIS_PATH),
        QString::fromLatin1(DBUS_PROPS_IFACE),
        QStringLiteral("Get"));
    rootMsg << QString::fromLatin1(MPRIS_ROOT_IFACE) << QStringLiteral("Identity");

    auto *idWatcher = new QDBusPendingCallWatcher(bus.asyncCall(rootMsg), this);
    connect(idWatcher, &QDBusPendingCallWatcher::finished, this, [this, service](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        QDBusPendingReply<QVariant> reply = *w;
        if (!reply.isValid() || !m_players.contains(service)) {
            return;
        }
        const QString id = reply.value().toString();
        if (!id.isEmpty()) {
            m_players[service].identity = id;
            if (m_activeService == service) {
                Q_EMIT stateChanged();
            }
        }
    });
}

void MediaService::handlePropertiesChanged(const QString &service,
                                           const QString &interface,
                                           const QVariantMap &changed)
{
    if (interface != QLatin1String(MPRIS_PLAYER_IFACE) || !m_players.contains(service)) {
        return;
    }
    applyChangedMap(m_players[service], changed);
    recomputeActivePlayer();
}

void MediaService::applyChangedMap(PlayerState &state, const QVariantMap &props)
{
    if (props.contains(QStringLiteral("PlaybackStatus"))) {
        state.playing = (props.value(QStringLiteral("PlaybackStatus")).toString() == QLatin1String("Playing"));
    }
    if (props.contains(QStringLiteral("Metadata"))) {
        const QVariantMap meta = unwrapVariantMap(props.value(QStringLiteral("Metadata")));
        state.title = meta.value(QStringLiteral("xesam:title")).toString();

        const QVariant artistVar = meta.value(QStringLiteral("xesam:artist"));
        if (artistVar.typeId() == QMetaType::QStringList) {
            state.artist = artistVar.toStringList().join(QStringLiteral(", "));
        } else {
            state.artist = artistVar.toString();
        }
        state.artUrl = meta.value(QStringLiteral("mpris:artUrl")).toString();
    }
}

void MediaService::recomputeActivePlayer()
{
    QString best;
    for (auto it = m_players.cbegin(); it != m_players.cend(); ++it) {
        if (it->playing) {
            best = it.key();
            break;
        }
    }
    if (best.isEmpty()) {
        for (auto it = m_players.cbegin(); it != m_players.cend(); ++it) {
            if (!it->title.isEmpty()) {
                best = it.key();
                break;
            }
        }
    }
    if (best.isEmpty() && !m_players.isEmpty()) {
        best = m_players.firstKey();
    }

    m_activeService = best;
    Q_EMIT stateChanged();
}

bool MediaService::playing() const
{
    return m_players.contains(m_activeService) && m_players.value(m_activeService).playing;
}

QString MediaService::title() const
{
    return m_players.value(m_activeService).title;
}

QString MediaService::artist() const
{
    return m_players.value(m_activeService).artist;
}

QString MediaService::artUrl() const
{
    return m_players.value(m_activeService).artUrl;
}

QString MediaService::playerName() const
{
    return m_players.value(m_activeService).identity;
}

void MediaService::sendPlayerCommand(const QString &method)
{
    if (m_activeService.isEmpty()) {
        return;
    }
    QDBusMessage msg = QDBusMessage::createMethodCall(
        m_activeService,
        QString::fromLatin1(MPRIS_PATH),
        QString::fromLatin1(MPRIS_PLAYER_IFACE),
        method);
    QDBusConnection::sessionBus().asyncCall(msg);
}

void MediaService::playPause()
{
    sendPlayerCommand(QStringLiteral("PlayPause"));
}

void MediaService::next()
{
    sendPlayerCommand(QStringLiteral("Next"));
}

void MediaService::previous()
{
    sendPlayerCommand(QStringLiteral("Previous"));
}
