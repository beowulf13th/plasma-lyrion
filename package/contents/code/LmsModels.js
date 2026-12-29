.pragma library

function toNumber(value, fallback) {
    if (value === undefined || value === null || value === "") {
        return fallback;
    }
    var number = Number(value);
    return Number.isFinite(number) ? number : fallback;
}

function toNullableNumber(value) {
    return toNumber(value, null);
}

function toBoolean(value) {
    if (typeof value === "string") {
        return value === "1" || value.toLowerCase() === "true";
    }
    return value === 1 || value === true;
}

function stringValue(value) {
    return value === undefined || value === null ? "" : String(value);
}

function parsePlayers(result) {
    var loop = result && Array.isArray(result.players_loop) ? result.players_loop : [];
    return loop.map(function(raw) {
        return {
            id: stringValue(raw.playerid),
            name: stringValue(raw.name),
            connected: toBoolean(raw.connected),
            model: stringValue(raw.modelname || raw.model)
        };
    }).filter(function(player) {
        return player.id.length > 0;
    });
}

function parseTrack(raw, fallbackIndex, currentIndex) {
    var index = toNumber(raw["playlist index"], fallbackIndex);
    return {
        index: index,
        id: raw.id === undefined || raw.id === null ? null : String(raw.id),
        title: stringValue(raw.title || raw.name),
        artist: stringValue(raw.artist),
        album: stringValue(raw.album),
        durationSeconds: toNullableNumber(raw.duration),
        isCurrent: index === currentIndex
    };
}

function emptyStatus() {
    return {
        mode: "unknown",
        connected: false,
        currentIndex: -1,
        trackCount: 0,
        playlistTimestamp: null,
        currentTrack: null
    };
}

function parsePlayerStatus(result) {
    if (!result || typeof result !== "object") {
        throw new Error("Missing player status");
    }

    var mode = ["play", "pause", "stop"].indexOf(result.mode) >= 0 ? result.mode : "unknown";
    var currentIndex = toNumber(result.playlist_cur_index, -1);
    var trackCount = toNumber(result.playlist_tracks, 0);
    var loop = Array.isArray(result.playlist_loop) ? result.playlist_loop : [];

    return {
        mode: mode,
        connected: toBoolean(result.player_connected),
        currentIndex: currentIndex,
        trackCount: trackCount,
        playlistTimestamp: toNullableNumber(result.playlist_timestamp),
        currentTrack: loop.length > 0 ? parseTrack(loop[0], currentIndex, currentIndex) : null
    };
}

function parseQueuePage(result, start, currentIndex) {
    if (!result || typeof result !== "object") {
        throw new Error("Missing queue page");
    }
    var loop = Array.isArray(result.playlist_loop) ? result.playlist_loop : [];
    return {
        tracks: loop.map(function(raw, offset) {
            return parseTrack(raw, start + offset, currentIndex);
        }),
        rawCount: loop.length,
        totalCount: toNumber(result.playlist_tracks, null),
        currentIndex: toNumber(result.playlist_cur_index, currentIndex),
        playlistTimestamp: toNullableNumber(result.playlist_timestamp)
    };
}

function parseSavedPlaylists(result) {
    var loop = result && Array.isArray(result.playlists_loop) ? result.playlists_loop : [];
    return loop.map(function(raw) {
        return {
            id: raw.id === undefined || raw.id === null ? "" : String(raw.id),
            name: stringValue(raw.playlist || raw.name),
            url: raw.url === undefined || raw.url === null ? null : String(raw.url)
        };
    });
}

function savedPlaylistTotal(result) {
    return toNumber(result && result.count, null);
}

function parseRandomMixes(result) {
    var loop = result && Array.isArray(result.rndmix_loop) ? result.rndmix_loop : [];
    return loop.map(function(raw) {
        return {
            name: stringValue(raw.name),
            mix: stringValue(raw.mix)
        };
    }).filter(function(mix) {
        return mix.name.length > 0;
    });
}

function nextPageStart(accumulatedCount, lastPageCount, totalCount, requestedCount) {
    if (lastPageCount <= 0 || lastPageCount < requestedCount) {
        return -1;
    }
    if (totalCount !== null && accumulatedCount >= totalCount) {
        return -1;
    }
    return accumulatedCount;
}

function statusMarker(status) {
    if (!status || status.playlistTimestamp === null) {
        return "";
    }
    return String(status.playlistTimestamp) + ":" + String(status.trackCount)
            + ":" + String(status.currentIndex);
}

function queueSignature(tracks, currentIndex) {
    return JSON.stringify({
        currentIndex: currentIndex,
        tracks: tracks.map(function(track) {
            return [track.index, track.id, track.title, track.artist, track.album,
                    track.durationSeconds];
        })
    });
}

function isContextCurrent(context, current) {
    return !!context && context.generation === current.generation
            && context.baseUrl === current.baseUrl
            && context.playerId === current.playerId;
}
