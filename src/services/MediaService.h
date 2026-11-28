#pragma once

#include <QMap>
#include <QObject>
#include <QStringList>
#include <QVariantMap>

class MediaService;

class MprisWatcher : public QObject
{
    Q_OBJECT

public:
    MprisWatcher(QString service, MediaService *owner);

public Q_SLOTS:
    void onPropertiesChanged(const QString &interface,
                             const QVariantMap &changed,
                             const QStringList &invalidated);

private:
    QString m_service;
    MediaService *m_owner = nullptr;
};

class MediaService : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool hasPlayer READ hasPlayer NOTIFY stateChanged)
    Q_PROPERTY(bool playing READ playing NOTIFY stateChanged)
    Q_PROPERTY(QString title READ title NOTIFY stateChanged)
    Q_PROPERTY(QString artist READ artist NOTIFY stateChanged)
    Q_PROPERTY(QString artUrl READ artUrl NOTIFY stateChanged)
    Q_PROPERTY(QString playerName READ playerName NOTIFY stateChanged)

public:
    explicit MediaService(QObject *parent = nullptr);

    bool hasPlayer() const { return !m_activeService.isEmpty(); }
    bool playing() const;
    QString title() const;
    QString artist() const;
    QString artUrl() const;
    QString playerName() const;

    Q_INVOKABLE void playPause();
    Q_INVOKABLE void next();
    Q_INVOKABLE void previous();

    void handlePropertiesChanged(const QString &service,
                                 const QString &interface,
                                 const QVariantMap &changed);

Q_SIGNALS:
    void stateChanged();

private Q_SLOTS:
    void onNameOwnerChanged(const QString &name, const QString &oldOwner, const QString &newOwner);

private:
    struct PlayerState {
        QString service;
        QString identity;
        bool playing = false;
        QString title;
        QString artist;
        QString artUrl;
        MprisWatcher *watcher = nullptr;
    };

    void scanExistingPlayers();
    void registerPlayer(const QString &service);
    void unregisterPlayer(const QString &service);
    void fetchPlayerProperties(const QString &service);
    void applyChangedMap(PlayerState &state, const QVariantMap &props);
    void recomputeActivePlayer();
    void sendPlayerCommand(const QString &method);

    QMap<QString, PlayerState> m_players;
    QString m_activeService;
};
