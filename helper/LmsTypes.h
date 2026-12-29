#pragma once

#include <QString>

struct TrackInfo
{
    QString id;
    QString title;
    QString artist;
    QString album;
    double durationSeconds = -1.0;
    int index = -1;
};

struct PlayerStatusInfo
{
    QString mode = QStringLiteral("unknown");
    QString playerName;
    bool connected = false;
    bool hasTrack = false;
    int currentIndex = -1;
    int trackCount = 0;
    double positionSeconds = 0.0;
    TrackInfo currentTrack;
};
