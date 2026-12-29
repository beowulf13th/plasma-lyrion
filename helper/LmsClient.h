#pragma once

#include "LmsTypes.h"

#include <QJsonArray>
#include <QNetworkAccessManager>
#include <QObject>
#include <QTimer>

class LmsClient final : public QObject
{
    Q_OBJECT

public:
    explicit LmsClient(const QString &serverUrl, const QString &playerId,
                       int intervalMs, int timeoutMs, QObject *parent = nullptr);

    void start();
    void refresh();
    void playPause();
    void play();
    void pause();
    void stop();
    void next();
    void previous();

    const PlayerStatusInfo &status() const;

signals:
    void statusReceived(const PlayerStatusInfo &status);
    void connectionError(const QString &message);
    void commandFailed(const QString &message);

private:
    using Callback = std::function<void(const QJsonObject &, const QString &)>;

    void request(const QJsonArray &command, Callback callback);
    void sendCommand(const QJsonArray &command);
    void reportError(const QString &message);

    QNetworkAccessManager m_network;
    QTimer m_pollTimer;
    QString m_serverUrl;
    QString m_playerId;
    int m_timeoutMs;
    bool m_statusPending = false;
    bool m_commandPending = false;
    bool m_pollPending = false;
    int m_revision = 0;
    PlayerStatusInfo m_status;
    QString m_lastError;
};
