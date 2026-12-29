#include "LmsClient.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QScopeGuard>

namespace {
double numberValue(const QJsonValue &value, double fallback)
{
    if (value.isDouble()) {
        return value.toDouble(fallback);
    }
    if (value.isString()) {
        bool ok = false;
        const double result = value.toString().toDouble(&ok);
        return ok ? result : fallback;
    }
    return fallback;
}

bool boolValue(const QJsonValue &value)
{
    if (value.isBool()) {
        return value.toBool();
    }
    if (value.isString()) {
        const QString text = value.toString();
        return text == QLatin1String("1") || text.compare(QLatin1String("true"), Qt::CaseInsensitive) == 0;
    }
    return value.toInt() == 1;
}

QString stringValue(const QJsonValue &value)
{
    if (value.isString()) {
        return value.toString();
    }
    if (value.isDouble()) {
        return QString::number(value.toInt());
    }
    return {};
}
}

LmsClient::LmsClient(const QString &serverUrl, const QString &playerId,
                     int intervalMs, int timeoutMs, QObject *parent)
    : QObject(parent)
    , m_serverUrl(serverUrl)
    , m_playerId(playerId)
    , m_timeoutMs(timeoutMs)
{
    m_pollTimer.setInterval(intervalMs);
    m_pollTimer.setSingleShot(true);
    connect(&m_pollTimer, &QTimer::timeout, this, [this] {
        m_pollPending = false;
        refresh();
    });
}

void LmsClient::start()
{
    refresh();
}

const PlayerStatusInfo &LmsClient::status() const
{
    return m_status;
}

void LmsClient::refresh()
{
    if (m_statusPending || m_commandPending) {
        return;
    }
    m_statusPending = true;
    const int revision = m_revision;
    request(QJsonArray{QStringLiteral("status"), QStringLiteral("-"), 1, QStringLiteral("tags:ald")},
            [this, revision](const QJsonObject &result, const QString &error) {
        m_statusPending = false;
        if (revision != m_revision) {
            if (!m_commandPending) {
                refresh();
            }
            return;
        }
        if (!error.isEmpty()) {
            reportError(error);
        } else {
            PlayerStatusInfo status;
            const QString mode = result.value(QStringLiteral("mode")).toString();
            if (mode == QLatin1String("play") || mode == QLatin1String("pause")
                || mode == QLatin1String("stop")) {
                status.mode = mode;
            }
            status.connected = boolValue(result.value(QStringLiteral("player_connected")));
            status.playerName = stringValue(result.value(QStringLiteral("player_name")));
            status.currentIndex = static_cast<int>(numberValue(result.value(QStringLiteral("playlist_cur_index")), -1));
            status.trackCount = static_cast<int>(numberValue(result.value(QStringLiteral("playlist_tracks")), 0));
            status.positionSeconds = numberValue(result.value(QStringLiteral("time")), 0);

            const QJsonArray loop = result.value(QStringLiteral("playlist_loop")).toArray();
            if (!loop.isEmpty()) {
                const QJsonObject track = loop.first().toObject();
                status.hasTrack = true;
                status.currentTrack.id = stringValue(track.value(QStringLiteral("id")));
                status.currentTrack.title = stringValue(track.value(QStringLiteral("title")));
                status.currentTrack.artist = stringValue(track.value(QStringLiteral("artist")));
                status.currentTrack.album = stringValue(track.value(QStringLiteral("album")));
                status.currentTrack.durationSeconds = numberValue(track.value(QStringLiteral("duration")), -1);
                status.currentTrack.index = static_cast<int>(numberValue(track.value(QStringLiteral("playlist index")), status.currentIndex));
            }

            m_status = status;
            m_lastError.clear();
            emit statusReceived(status);
        }
        if (!m_pollPending) {
            m_pollPending = true;
            m_pollTimer.start();
        }
    });
}

void LmsClient::request(const QJsonArray &command, Callback callback)
{
    const QJsonObject body{
        {QStringLiteral("id"), 1},
        {QStringLiteral("method"), QStringLiteral("slim.request")},
        {QStringLiteral("params"), QJsonArray{m_playerId, command}}
    };
    QNetworkRequest networkRequest(QUrl(m_serverUrl + QStringLiteral("/jsonrpc.js")));
    networkRequest.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    networkRequest.setTransferTimeout(m_timeoutMs);
    QNetworkReply *reply = m_network.post(networkRequest, QJsonDocument(body).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [this, reply, callback = std::move(callback)] {
        const auto replyDeleter = qScopeGuard([reply] { reply->deleteLater(); });
        if (reply->error() != QNetworkReply::NoError) {
            callback({}, reply->errorString());
            return;
        }
        QJsonParseError parseError;
        const QJsonDocument document = QJsonDocument::fromJson(reply->readAll(), &parseError);
        if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
            callback({}, QStringLiteral("Invalid JSON response"));
            return;
        }
        const QJsonValue result = document.object().value(QStringLiteral("result"));
        if (!result.isObject()) {
            callback({}, QStringLiteral("Missing JSON-RPC result"));
            return;
        }
        callback(result.toObject(), {});
    });
}

void LmsClient::sendCommand(const QJsonArray &command)
{
    if (m_commandPending || !m_status.connected) {
        return;
    }
    m_commandPending = true;
    ++m_revision;
    request(command, [this](const QJsonObject &, const QString &error) {
        m_commandPending = false;
        if (!error.isEmpty()) {
            emit commandFailed(error);
        }
        refresh();
    });
}

void LmsClient::playPause()
{
    if (m_commandPending) {
        return;
    }
    if (m_status.mode == QLatin1String("play")) {
        sendCommand(QJsonArray{QStringLiteral("pause"), 1});
    } else if (m_status.mode == QLatin1String("pause")) {
        sendCommand(QJsonArray{QStringLiteral("pause"), 0});
    } else if (m_status.mode == QLatin1String("stop") && m_status.trackCount > 0) {
        sendCommand(QJsonArray{QStringLiteral("play")});
    }
}

void LmsClient::play()
{
    if (m_status.mode == QLatin1String("pause")) {
        sendCommand(QJsonArray{QStringLiteral("pause"), 0});
    } else if (m_status.mode == QLatin1String("stop") && m_status.trackCount > 0) {
        sendCommand(QJsonArray{QStringLiteral("play")});
    }
}

void LmsClient::pause()
{
    if (m_status.mode == QLatin1String("play")) {
        sendCommand(QJsonArray{QStringLiteral("pause"), 1});
    }
}

void LmsClient::stop()
{
    if (m_status.connected) {
        sendCommand(QJsonArray{QStringLiteral("stop")});
    }
}

void LmsClient::next()
{
    if (m_status.trackCount > 0) {
        sendCommand(QJsonArray{QStringLiteral("playlist"), QStringLiteral("index"), QStringLiteral("+1")});
    }
}

void LmsClient::previous()
{
    if (m_status.trackCount > 0) {
        sendCommand(QJsonArray{QStringLiteral("playlist"), QStringLiteral("index"), QStringLiteral("-1")});
    }
}

void LmsClient::reportError(const QString &message)
{
    if (message != m_lastError) {
        m_lastError = message;
        emit connectionError(message);
    }
}
