import QtQuick
import "../code/LmsClient.js" as LmsClient
import "../code/LmsModels.js" as Models
import "../code/Formatters.js" as Formatters

QtObject {
    id: root

    property string serverUrl: ""
    property string configuredPlayerId: ""
    property string selectedPlayerId: ""
    property int refreshInterval: 2000
    property int requestTimeout: 5000
    property bool active: false
    property bool initialized: false
    property int generation: 0
    property int nextRequestId: 0
    property var baseUrl: ""

    property var players: []
    property bool playersLoading: false
    property bool playersLoaded: false
    property string connectionState: "unconfigured"
    property string connectionError: ""

    property var status: Models.emptyStatus()
    property bool statusLoading: false
    property string statusError: ""

    property var queue: []
    property bool queueLoading: false
    property bool queueLoaded: false
    property string queueError: ""
    property var queueMarker: null
    property string queueSignature: ""

    property var savedPlaylists: []
    property bool playlistsLoading: false
    property bool playlistsLoaded: false
    property bool playlistsRequested: false
    property string playlistsError: ""

    property var randomMixes: []
    property bool randomMixesLoading: false
    property bool randomMixesLoaded: false
    property bool randomMixesSupported: false
    property string randomMixesError: ""

    property bool controlBusy: false
    property string commandError: ""
    property string mprisError: ""

    property var pendingRequests: ({})
    property var transport: LmsClient.request
    property var translate: function(text) { return text; }

    property bool selectedPlayerConnected: {
        var playerList = players;
        var currentStatus = status;
        if (!currentStatus.connected) {
            return false;
        }
        for (var i = 0; i < playerList.length; ++i) {
            if (playerList[i].id === selectedPlayerId) {
                return playerList[i].connected;
            }
        }
        return false;
    }
    property bool playerCommandAvailable: connectionState === "connected"
            && selectedPlayerId.length > 0 && selectedPlayerConnected && !controlBusy
    property bool transportEnabled: playerCommandAvailable && status.trackCount > 0
    property bool playPauseEnabled: transportEnabled && status.mode !== "unknown"

    property Timer pollTimer: Timer {
        interval: root.refreshInterval
        repeat: true
        running: root.active && root.initialized && root.baseUrl.length > 0
        onTriggered: root.refresh()
    }

    property Component requestTimerComponent: Component {
        Timer {}
    }

    onServerUrlChanged: {
        if (initialized) {
            resetServer();
        }
    }

    onActiveChanged: {
        if (!initialized) {
            return;
        }
        if (active) {
            refresh();
        } else {
            pollTimer.stop();
        }
    }

    Component.onCompleted: {
        initialized = true;
        resetServer();
    }

    Component.onDestruction: {
        generation++;
        abortAllRequests();
    }

    function createTimeoutTimer(interval, callback) {
        var timer = requestTimerComponent.createObject(root, {
            interval: interval,
            repeat: false
        });
        timer.triggered.connect(callback);
        return {
            start: function() { timer.start(); },
            stop: function() { timer.stop(); },
            destroy: function() { timer.destroy(); }
        };
    }

    function currentContext() {
        return {
            generation: generation,
            baseUrl: baseUrl,
            playerId: selectedPlayerId
        };
    }

    function isCurrent(context) {
        return Models.isContextCurrent(context, {
            generation: generation,
            baseUrl: baseUrl,
            playerId: selectedPlayerId
        });
    }

    function cancelRequest(key) {
        var entry = pendingRequests[key];
        if (entry) {
            delete pendingRequests[key];
            if (entry.handle) {
                entry.handle.abort();
            }
        }
    }

    function abortAllRequests() {
        var keys = Object.keys(pendingRequests);
        for (var i = 0; i < keys.length; ++i) {
            cancelRequest(keys[i]);
        }
        pendingRequests = {};
    }

    function sendRequest(key, rpcPlayerId, command, context, callback) {
        cancelRequest(key);
        var entry = { id: ++nextRequestId, handle: null };
        pendingRequests[key] = entry;
        var options = {
            baseUrl: context.baseUrl,
            playerId: rpcPlayerId,
            command: command,
            timeoutMs: requestTimeout,
            timerFactory: createTimeoutTimer,
            callback: function(error, result) {
                if (pendingRequests[key] && pendingRequests[key].id === entry.id) {
                    delete pendingRequests[key];
                }
                callback(error, result);
            }
        };
        entry.handle = transport(options);
    }

    function connectionMessage(error) {
        if (error && (error.type === "invalidJson" || error.type === "invalidResponse")) {
            return translate("The server returned an invalid response.");
        }
        return translate("Could not connect to Lyrion. Check the server address and network.");
    }

    function clearPlayerState() {
        status = Models.emptyStatus();
        statusLoading = false;
        statusError = "";
        queue = [];
        queueLoading = false;
        queueLoaded = false;
        queueError = "";
        queueMarker = null;
        queueSignature = "";
        controlBusy = false;
        commandError = "";
    }

    function resetServer() {
        generation++;
        abortAllRequests();
        baseUrl = Formatters.normalizeBaseUrl(serverUrl);
        players = [];
        playersLoading = false;
        playersLoaded = false;
        savedPlaylists = [];
        playlistsLoading = false;
        playlistsLoaded = false;
        playlistsError = "";
        randomMixes = [];
        randomMixesLoading = false;
        randomMixesLoaded = false;
        randomMixesSupported = false;
        randomMixesError = "";
        clearPlayerState();

        if (baseUrl === "") {
            connectionState = "unconfigured";
            connectionError = "";
            return;
        }
        if (baseUrl === null) {
            connectionState = "error";
            connectionError = translate("Enter a valid HTTP or HTTPS server address.");
            return;
        }

        connectionState = "connecting";
        connectionError = "";
        loadPlayers();
    }

    function resetPlayer() {
        generation++;
        abortAllRequests();
        playersLoading = false;
        playlistsLoading = false;
        playlistsError = "";
        randomMixesLoading = false;
        if (!playlistsLoaded) {
            savedPlaylists = [];
        }
        if (!randomMixesLoaded || !randomMixesSupported) {
            randomMixes = [];
        }
        clearPlayerState();

        if (selectedPlayerId.length > 0 && baseUrl) {
            loadStatus(true);
            if (playlistsRequested) {
                loadPlaylists(false);
                loadRandomMixes(false);
            }
        }
    }

    function findPlayer(playerId) {
        for (var i = 0; i < players.length; ++i) {
            if (players[i].id === playerId) {
                return players[i];
            }
        }
        return null;
    }

    function choosePlayer() {
        var preferredId = selectedPlayerId || configuredPlayerId;
        var desiredId = findPlayer(preferredId) ? preferredId : "";
        if (!desiredId) {
            var connected = players.filter(function(player) { return player.connected; });
            if (connected.length === 1) {
                desiredId = connected[0].id;
            }
        }

        if (desiredId !== selectedPlayerId) {
            selectedPlayerId = desiredId;
            resetPlayer();
        } else if (desiredId && status.mode === "unknown" && !statusLoading) {
            loadStatus(false);
            if (playlistsRequested) {
                loadPlaylists(false);
                loadRandomMixes(false);
            }
        }
    }

    function selectPlayer(playerId) {
        if (!findPlayer(playerId) || playerId === selectedPlayerId) {
            return;
        }
        selectedPlayerId = playerId;
        resetPlayer();
    }

    function loadPlayers() {
        if (playersLoading || !baseUrl) {
            return;
        }
        playersLoading = true;
        playersLoaded = false;
        connectionState = "connecting";
        var context = currentContext();
        sendRequest("players", "", ["players", 0, 100], context, function(error, result) {
            if (!isCurrent(context) || (error && error.type === "aborted")) {
                return;
            }
            playersLoading = false;
            if (error) {
                var hadConnectionError = connectionState === "error";
                playersLoaded = false;
                connectionState = "error";
                connectionError = connectionMessage(error);
                status = Models.emptyStatus();
                if (!hadConnectionError) {
                    console.warn("Lyrion player list request failed:", error.type);
                }
                return;
            }

            try {
                players = Models.parsePlayers(result);
            } catch (parseError) {
                playersLoaded = false;
                connectionState = "error";
                connectionError = translate("The server returned an invalid response.");
                console.warn("Lyrion player list parsing failed:", parseError);
                return;
            }

            playersLoaded = true;
            connectionState = "connected";
            connectionError = "";
            choosePlayer();
        });
    }

    function updatePlayerConnection(connected) {
        var changed = false;
        var updated = players.map(function(player) {
            if (player.id === selectedPlayerId && player.connected !== connected) {
                changed = true;
                return {
                    id: player.id,
                    name: player.name,
                    connected: connected,
                    model: player.model
                };
            }
            return player;
        });
        if (changed) {
            players = updated;
        }
    }

    function loadStatus(forceQueue) {
        if (statusLoading || controlBusy || !selectedPlayerId || !baseUrl
                || connectionState !== "connected") {
            return;
        }
        statusLoading = true;
        var context = currentContext();
        sendRequest("status", selectedPlayerId, ["status", "-", 1, "tags:ald"], context,
                    function(error, result) {
            if (!isCurrent(context) || (error && error.type === "aborted")) {
                return;
            }
            statusLoading = false;
            if (error) {
                var message = connectionMessage(error);
                if (!statusError) {
                    console.warn("Lyrion status request failed:", error.type);
                }
                statusError = message;
                connectionState = "error";
                connectionError = message;
                status = Models.emptyStatus();
                return;
            }

            var newStatus;
            try {
                newStatus = Models.parsePlayerStatus(result);
            } catch (parseError) {
                statusError = translate("The server returned an invalid response.");
                connectionState = "error";
                connectionError = statusError;
                status = Models.emptyStatus();
                console.warn("Lyrion status parsing failed:", parseError);
                return;
            }

            status = newStatus;
            statusError = "";
            connectionState = "connected";
            connectionError = "";
            updatePlayerConnection(newStatus.connected);

            if (!newStatus.connected) {
                queue = [];
                queueLoaded = false;
                queueLoading = false;
                queueError = "";
                queueMarker = null;
                queueSignature = "";
                return;
            }
            if (newStatus.trackCount <= 0) {
                queue = [];
                queueLoaded = true;
                queueLoading = false;
                queueError = "";
                queueMarker = Models.statusMarker(newStatus);
                queueSignature = "";
                return;
            }

            var marker = Models.statusMarker(newStatus);
            // Without a timestamp, fetch and compare the complete queue instead of redrawing it blindly.
            if (forceQueue || !queueLoaded || marker === "" || marker !== queueMarker) {
                loadQueue();
            }
        });
    }

    function loadQueue() {
        if (queueLoading || !selectedPlayerId || !baseUrl || connectionState !== "connected") {
            return;
        }
        queueLoading = true;
        queueError = "";
        var accumulated = [];
        var markerAtStart = Models.statusMarker(status);
        var indexAtStart = status.currentIndex;
        var context = currentContext();

        function requestNextPage() {
            var start = accumulated.length;
            sendRequest("queue", context.playerId,
                        ["status", start, 200, "tags:ald"], context, function(error, result) {
                if (!isCurrent(context) || (error && error.type === "aborted")) {
                    return;
                }
                if (error) {
                    queueLoading = false;
                    queueError = connectionMessage(error);
                    console.warn("Lyrion queue request failed:", error.type);
                    return;
                }

                var page;
                try {
                    page = Models.parseQueuePage(result, start, indexAtStart);
                } catch (parseError) {
                    queueLoading = false;
                    queueError = translate("The server returned an invalid response.");
                    console.warn("Lyrion queue parsing failed:", parseError);
                    return;
                }

                accumulated = accumulated.concat(page.tracks);
                var next = Models.nextPageStart(accumulated.length, page.rawCount,
                                                page.totalCount, 200);
                if (next >= 0) {
                    requestNextPage();
                    return;
                }

                var signature = Models.queueSignature(accumulated, indexAtStart);
                if (signature !== queueSignature) {
                    queue = accumulated;
                    queueSignature = signature;
                }
                queueMarker = markerAtStart;
                queueLoaded = true;
                queueLoading = false;
                queueError = "";
            });
        }

        requestNextPage();
    }

    function refreshQueue() {
        if (selectedPlayerId && !queueLoading) {
            loadQueue();
        }
    }

    function ensurePlaylists() {
        playlistsRequested = true;
        loadPlaylists(false);
        loadRandomMixes(false);
    }

    function loadPlaylists(force) {
        if (playlistsLoading || (playlistsLoaded && !force) || !selectedPlayerId
                || !baseUrl || connectionState !== "connected") {
            return;
        }
        playlistsLoading = true;
        playlistsError = "";
        playlistsLoaded = false;
        var accumulated = [];
        var context = currentContext();

        function requestNextPage() {
            var start = accumulated.length;
            sendRequest("playlists", "", ["playlists", start, 200], context,
                        function(error, result) {
                if (!isCurrent(context) || (error && error.type === "aborted")) {
                    return;
                }
                if (error) {
                    playlistsLoading = false;
                    playlistsError = connectionMessage(error);
                    console.warn("Lyrion saved playlist request failed:", error.type);
                    return;
                }

                var page;
                var total;
                try {
                    page = Models.parseSavedPlaylists(result);
                    total = Models.savedPlaylistTotal(result);
                } catch (parseError) {
                    playlistsLoading = false;
                    playlistsError = translate("The server returned an invalid response.");
                    console.warn("Lyrion saved playlist parsing failed:", parseError);
                    return;
                }

                accumulated = accumulated.concat(page);
                var next = Models.nextPageStart(accumulated.length, page.length, total, 200);
                if (next >= 0) {
                    requestNextPage();
                    return;
                }

                savedPlaylists = accumulated;
                playlistsLoaded = true;
                playlistsLoading = false;
                playlistsError = "";
            });
        }

        requestNextPage();
    }

    function refreshPlaylists() {
        playlistsRequested = true;
        loadPlaylists(true);
        loadRandomMixes(true);
    }

    function loadRandomMixes(force) {
        if (randomMixesLoading || (randomMixesLoaded && randomMixesSupported && !force)
                || !selectedPlayerId || !baseUrl || connectionState !== "connected") {
            return;
        }
        randomMixesLoading = true;
        randomMixesLoaded = false;
        randomMixesError = "";
        var context = currentContext();
        sendRequest("randomMixes", "", ["material-skin", "rndmix", "act:list"], context,
                    function(error, result) {
            if (!isCurrent(context) || (error && error.type === "aborted")) {
                return;
            }
            randomMixesLoading = false;
            if (error) {
                randomMixes = [];
                randomMixesSupported = false;
                randomMixesError = error.type;
                randomMixesLoaded = true;
                console.info("Material Skin random mixes are unavailable:", error.type);
                return;
            }

            try {
                randomMixes = Models.parseRandomMixes(result);
                randomMixesSupported = true;
                randomMixesLoaded = true;
            } catch (parseError) {
                randomMixes = [];
                randomMixesSupported = false;
                randomMixesError = "invalidResponse";
                randomMixesLoaded = true;
                console.warn("Material Skin random mix parsing failed:", parseError);
            }
        });
    }

    function runCommand(command, failureMessage) {
        if (!playerCommandAvailable) {
            return;
        }
        cancelRequest("status");
        cancelRequest("queue");
        statusLoading = false;
        queueLoading = false;
        controlBusy = true;
        commandError = "";
        var context = currentContext();
        sendRequest("control", selectedPlayerId, command, context, function(error, result) {
            if (!isCurrent(context) || (error && error.type === "aborted")) {
                return;
            }
            controlBusy = false;
            if (error) {
                commandError = failureMessage;
                console.warn("Lyrion playback command failed:", error.type);
                return;
            }
            loadStatus(true);
        });
    }

    function togglePlayback() {
        if (!playPauseEnabled) {
            return;
        }
        if (status.mode === "play") {
            runCommand(["pause", 1], translate("Could not change the playback state."));
        } else if (status.mode === "pause") {
            runCommand(["pause", 0], translate("Could not change the playback state."));
        } else if (status.mode === "stop") {
            runCommand(["play"], translate("Could not change the playback state."));
        }
    }

    function previousTrack() {
        if (transportEnabled) {
            runCommand(["playlist", "index", "-1"], translate("Could not switch to the previous track."));
        }
    }

    function nextTrack() {
        if (transportEnabled) {
            runCommand(["playlist", "index", "+1"], translate("Could not switch to the next track."));
        }
    }

    function playSavedPlaylist(playlist) {
        if (!playerCommandAvailable || !playlist) {
            return;
        }
        var selector = playlist.id ? "playlist_id:" + playlist.id
                                   : "playlist_name:" + playlist.name;
        runCommand(["playlistcontrol", "cmd:load", selector],
                   translate("Could not start the playlist."));
    }

    function playRandomMix(mix) {
        if (!playerCommandAvailable || !mix || !mix.name) {
            return;
        }
        runCommand(["material-skin-client", "rndmix", "act:play", "name:" + mix.name],
                   translate("Could not start the random mix."));
    }

    function refresh() {
        if (!active || !baseUrl) {
            return;
        }
        if (connectionState === "error" || !playersLoaded) {
            loadPlayers();
        } else if (selectedPlayerId) {
            loadStatus(false);
        }
    }

    function retry() {
        if (!baseUrl) {
            return;
        }
        if (connectionState === "error" || !playersLoaded) {
            loadPlayers();
        } else {
            loadStatus(true);
            if (playlistsRequested) {
                loadPlaylists(true);
                loadRandomMixes(true);
            }
        }
    }
}
