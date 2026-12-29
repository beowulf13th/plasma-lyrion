#include "MprisService.h"

#include <QDBusMessage>
#include <QDebug>

namespace {
const QString busName = QStringLiteral("org.mpris.MediaPlayer2.lyrioncontrol");
const QString objectPath = QStringLiteral("/org/mpris/MediaPlayer2");
const QString playerInterface = QStringLiteral("org.mpris.MediaPlayer2.Player");

QString trackObjectPath(const TrackInfo &track)
{
    QString id = track.id.isEmpty() ? QStringLiteral("track") : track.id;
    for (QChar &character : id) {
        const ushort value = character.unicode();
        const bool valid = (value >= 'a' && value <= 'z') || (value >= 'A' && value <= 'Z')
            || (value >= '0' && value <= '9') || character == QLatin1Char('_');
        if (!valid) {
            character = QLatin1Char('_');
        }
    }
    return QStringLiteral("/org/mpris/MediaPlayer2/lyrioncontrol/track/%1_%2")
        .arg(id).arg(track.index >= 0 ? track.index : 0);
}
}

MprisRootAdaptor::MprisRootAdaptor(MprisService *service)
    : QDBusAbstractAdaptor(service)
{
}

MprisPlayerAdaptor::MprisPlayerAdaptor(MprisService *service)
    : QDBusAbstractAdaptor(service)
    , m_service(service)
{
}

QString MprisPlayerAdaptor::playbackStatus() const
{
    return m_service->playbackStatus();
}

QVariantMap MprisPlayerAdaptor::metadata() const
{
    return m_service->metadata();
}

qlonglong MprisPlayerAdaptor::position() const
{
    return m_service->position();
}

bool MprisPlayerAdaptor::canGoNext() const
{
    return m_service->canGoNext();
}

bool MprisPlayerAdaptor::canGoPrevious() const
{
    return m_service->canGoPrevious();
}

bool MprisPlayerAdaptor::canPlay() const
{
    return m_service->canPlay();
}

bool MprisPlayerAdaptor::canPause() const
{
    return m_service->canPause();
}

bool MprisPlayerAdaptor::canControl() const
{
    return m_service->canControl();
}

void MprisPlayerAdaptor::Next()
{
    m_service->client()->next();
}

void MprisPlayerAdaptor::Previous()
{
    m_service->client()->previous();
}

void MprisPlayerAdaptor::Pause()
{
    m_service->client()->pause();
}

void MprisPlayerAdaptor::PlayPause()
{
    m_service->client()->playPause();
}

void MprisPlayerAdaptor::Stop()
{
    m_service->client()->stop();
}

void MprisPlayerAdaptor::Play()
{
    m_service->client()->play();
}

MprisService::MprisService(const QString &serverUrl, const QString &playerId,
                           int intervalMs, int timeoutMs, QObject *parent)
    : QObject(parent)
    , m_bus(QDBusConnection::sessionBus())
    , m_client(new LmsClient(serverUrl, playerId, intervalMs, timeoutMs, this))
{
}

MprisService::~MprisService()
{
    if (m_bus.isConnected()) {
        m_bus.unregisterObject(objectPath);
        if (m_registered) {
            m_bus.unregisterService(busName);
        }
    }
}

bool MprisService::initialize()
{
    if (!m_bus.isConnected()) {
        qWarning() << "Cannot connect to the session D-Bus";
        return false;
    }

    new MprisRootAdaptor(this);
    new MprisPlayerAdaptor(this);
    if (!m_bus.registerObject(objectPath, this, QDBusConnection::ExportAdaptors)) {
        qWarning() << "Cannot register the MPRIS object:" << m_bus.lastError().message();
        return false;
    }
    if (!m_bus.registerService(busName)) {
        qWarning() << "Cannot register the MPRIS service:" << m_bus.lastError().message();
        return false;
    }
    m_registered = true;

    connect(m_client, &LmsClient::statusReceived, this, &MprisService::updateStatus);
    connect(m_client, &LmsClient::connectionError, this, &MprisService::setUnavailable);
    connect(m_client, &LmsClient::commandFailed, this, [](const QString &message) {
        qWarning().noquote() << "Lyrion command failed:" << message;
    });
    qInfo() << "Lyrion Control MPRIS service started";
    m_client->start();
    return true;
}

QString MprisService::playbackStatus() const
{
    if (!m_status.connected) {
        return QStringLiteral("Stopped");
    }
    if (m_status.mode == QLatin1String("play")) {
        return QStringLiteral("Playing");
    }
    if (m_status.mode == QLatin1String("pause")) {
        return QStringLiteral("Paused");
    }
    return QStringLiteral("Stopped");
}

QVariantMap MprisService::metadata() const
{
    QVariantMap metadata;
    if (!m_status.connected || !m_status.hasTrack) {
        return metadata;
    }

    const TrackInfo &track = m_status.currentTrack;
    metadata.insert(QStringLiteral("mpris:trackid"),
                    QVariant::fromValue(QDBusObjectPath(trackObjectPath(track))));
    metadata.insert(QStringLiteral("xesam:title"),
                    track.title.isEmpty() ? QStringLiteral("Lyrion Control") : track.title);
    if (!track.artist.isEmpty()) {
        metadata.insert(QStringLiteral("xesam:artist"), QStringList{track.artist});
    }
    if (!track.album.isEmpty()) {
        metadata.insert(QStringLiteral("xesam:album"), track.album);
    }
    if (track.durationSeconds >= 0) {
        metadata.insert(QStringLiteral("mpris:length"),
                        static_cast<qlonglong>(track.durationSeconds * 1000000.0));
    }
    return metadata;
}

qlonglong MprisService::position() const
{
    return static_cast<qlonglong>(m_status.positionSeconds * 1000000.0);
}

bool MprisService::canGoNext() const
{
    return m_status.connected && m_status.trackCount > 0;
}

bool MprisService::canGoPrevious() const
{
    return canGoNext();
}

bool MprisService::canPlay() const
{
    return m_status.connected && m_status.trackCount > 0;
}

bool MprisService::canPause() const
{
    return m_status.connected;
}

bool MprisService::canControl() const
{
    return m_status.connected;
}

void MprisService::updateStatus(const PlayerStatusInfo &status)
{
    const QString oldPlaybackStatus = playbackStatus();
    const QVariantMap oldMetadata = metadata();
    const bool oldCanGoNext = canGoNext();
    const bool oldCanPlay = canPlay();
    const bool oldCanControl = canControl();
    m_status = status;

    QStringList changed;
    if (oldPlaybackStatus != playbackStatus()) {
        changed.append(QStringLiteral("PlaybackStatus"));
    }
    if (oldMetadata != metadata()) {
        changed.append(QStringLiteral("Metadata"));
    }
    if (oldCanGoNext != canGoNext()) {
        changed.append(QStringLiteral("CanGoNext"));
        changed.append(QStringLiteral("CanGoPrevious"));
    }
    if (oldCanPlay != canPlay()) {
        changed.append(QStringLiteral("CanPlay"));
    }
    if (oldCanControl != canControl()) {
        changed.append(QStringLiteral("CanControl"));
        changed.append(QStringLiteral("CanPause"));
    }
    emitPlayerChanges(changed);
}

void MprisService::setUnavailable(const QString &message)
{
    qWarning().noquote() << "Lyrion status request failed:" << message;
    if (!m_status.connected && m_status.mode == QLatin1String("unknown")) {
        return;
    }
    m_status.connected = false;
    m_status.mode = QStringLiteral("unknown");
    m_status.hasTrack = false;
    m_status.trackCount = 0;
    emitPlayerChanges({QStringLiteral("PlaybackStatus"), QStringLiteral("Metadata"),
                       QStringLiteral("CanGoNext"), QStringLiteral("CanGoPrevious"),
                       QStringLiteral("CanPlay"), QStringLiteral("CanPause"),
                       QStringLiteral("CanControl")});
}

void MprisService::emitPlayerChanges(const QStringList &propertyNames)
{
    if (propertyNames.isEmpty() || !m_registered) {
        return;
    }
    QVariantMap changed;
    for (const QString &name : propertyNames) {
        changed.insert(name, playerProperty(name));
    }
    QDBusMessage message = QDBusMessage::createSignal(
        objectPath, QStringLiteral("org.freedesktop.DBus.Properties"),
        QStringLiteral("PropertiesChanged"));
    message.setArguments({playerInterface, changed, QStringList{}});
    m_bus.send(message);
}

QVariant MprisService::playerProperty(const QString &name) const
{
    if (name == QLatin1String("PlaybackStatus")) {
        return playbackStatus();
    }
    if (name == QLatin1String("Metadata")) {
        return metadata();
    }
    if (name == QLatin1String("CanGoNext")) {
        return canGoNext();
    }
    if (name == QLatin1String("CanGoPrevious")) {
        return canGoPrevious();
    }
    if (name == QLatin1String("CanPlay")) {
        return canPlay();
    }
    if (name == QLatin1String("CanPause")) {
        return canPause();
    }
    if (name == QLatin1String("CanControl")) {
        return canControl();
    }
    return {};
}
