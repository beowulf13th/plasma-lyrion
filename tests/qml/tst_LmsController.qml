import QtQuick
import QtTest
import "../../package/contents/ui" as Ui

TestCase {
    id: test
    name: "LmsController"

    Component {
        id: controllerComponent
        Ui.LmsController {}
    }

    function createController() {
        var controller = controllerComponent.createObject(test);
        var requests = [];
        controller.transport = function(options) {
            var request = { options: options, aborted: false };
            request.handle = {
                abort: function() { request.aborted = true; }
            };
            requests.push(request);
            return request.handle;
        };
        return { controller: controller, requests: requests };
    }

    function respond(request, result) {
        request.options.callback(null, result);
    }

    function failRequest(request, type) {
        request.options.callback({ type: type }, null);
    }

    function playersResult(count) {
        var loop = [];
        for (var i = 0; i < count; ++i) {
            loop.push({
                playerid: "player" + (i + 1),
                name: "Player " + (i + 1),
                connected: 1,
                model: "test"
            });
        }
        return { players_loop: loop, count: count };
    }

    function statusResult(trackCount) {
        return {
            mode: trackCount > 0 ? "play" : "stop",
            player_connected: 1,
            playlist_cur_index: 0,
            playlist_tracks: trackCount,
            playlist_timestamp: 123.5,
            playlist_loop: trackCount > 0 ? [{
                id: 10,
                title: "Track",
                "playlist index": 0,
                duration: 60
            }] : []
        };
    }

    function queuePage(start, count, total) {
        var loop = [];
        for (var i = 0; i < count; ++i) {
            loop.push({
                id: start + i,
                title: "Track " + (start + i),
                "playlist index": start + i
            });
        }
        return {
            playlist_cur_index: 0,
            playlist_tracks: total,
            playlist_timestamp: 123.5,
            playlist_loop: loop
        };
    }

    function test_singleConnectedPlayerIsSelectedAutomatically() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.serverUrl = "http://server:9000";
        compare(fixture.requests.length, 1);
        compare(JSON.stringify(fixture.requests[0].options.command), JSON.stringify(["players", 0, 100]));

        respond(fixture.requests[0], playersResult(1));
        compare(controller.selectedPlayerId, "player1");
        compare(fixture.requests.length, 2);
        respond(fixture.requests[1], statusResult(0));
        compare(controller.status.mode, "stop");
        compare(controller.playerCommandAvailable, true);
        compare(controller.transportEnabled, false);
        compare(controller.pollTimer.running, false);
        controller.destroy();
    }

    function test_responseFromPreviousPlayerIsIgnored() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.serverUrl = "http://server:9000";
        respond(fixture.requests[0], playersResult(2));
        compare(controller.selectedPlayerId, "");

        controller.selectPlayer("player1");
        var oldRequest = fixture.requests[1];
        controller.selectPlayer("player2");
        compare(oldRequest.aborted, true);
        compare(fixture.requests.length, 3);

        respond(oldRequest, statusResult(5));
        compare(controller.selectedPlayerId, "player2");
        compare(controller.status.trackCount, 0);
        respond(fixture.requests[2], statusResult(0));
        compare(controller.status.trackCount, 0);
        compare(controller.status.mode, "stop");
        controller.destroy();
    }

    function test_queueLoadsEveryPage() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.serverUrl = "http://server:9000";
        respond(fixture.requests[0], playersResult(1));
        respond(fixture.requests[1], statusResult(450));
        compare(fixture.requests.length, 3);
        compare(fixture.requests[2].options.command[1], 0);

        respond(fixture.requests[2], queuePage(0, 200, 450));
        compare(fixture.requests.length, 4);
        compare(fixture.requests[3].options.command[1], 200);
        respond(fixture.requests[3], queuePage(200, 200, 450));
        compare(fixture.requests.length, 5);
        compare(fixture.requests[4].options.command[1], 400);
        respond(fixture.requests[4], queuePage(400, 50, 450));

        compare(controller.queue.length, 450);
        compare(controller.queue[449].index, 449);
        compare(controller.queueLoading, false);
        compare(controller.queueLoaded, true);
        controller.destroy();
    }

    function test_playbackCommandCannotBeSentTwice() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.serverUrl = "http://server:9000";
        respond(fixture.requests[0], playersResult(1));
        respond(fixture.requests[1], statusResult(1));
        compare(controller.transportEnabled, true);

        controller.togglePlayback();
        compare(controller.controlBusy, true);
        var count = fixture.requests.length;
        var commandRequest = fixture.requests[count - 1];
        compare(JSON.stringify(commandRequest.options.command), JSON.stringify(["pause", 1]));
        controller.togglePlayback();
        compare(fixture.requests.length, count);

        respond(commandRequest, {});
        compare(controller.controlBusy, false);
        compare(fixture.requests.length, count + 1);
        controller.destroy();
    }

    function test_savedPlaylistUsesStableId() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.serverUrl = "http://server:9000";
        respond(fixture.requests[0], playersResult(1));
        respond(fixture.requests[1], statusResult(0));
        controller.ensurePlaylists();
        compare(fixture.requests.length, 4);
        respond(fixture.requests[2], {
            count: 1,
            playlists_loop: [{ id: 42, playlist: "Музыка & джаз" }]
        });
        respond(fixture.requests[3], { rndmix_loop: "" });
        compare(controller.savedPlaylists.length, 1);

        controller.playSavedPlaylist(controller.savedPlaylists[0]);
        var commandRequest = fixture.requests[4];
        compare(JSON.stringify(commandRequest.options.command), JSON.stringify([
            "playlistcontrol", "cmd:load", "playlist_id:42"
        ]));
        controller.destroy();
    }

    function test_randomMixUsesMaterialSkinName() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.serverUrl = "http://server:9000";
        respond(fixture.requests[0], playersResult(1));
        respond(fixture.requests[1], statusResult(0));
        controller.ensurePlaylists();
        respond(fixture.requests[2], { count: 0, playlists_loop: [] });
        respond(fixture.requests[3], {
            rndmix_loop: [{ name: "2TALL", mix: "track" }]
        });
        compare(controller.randomMixesSupported, true);
        compare(controller.randomMixes.length, 1);
        compare(controller.randomMixes[0].name, "2TALL");

        controller.playRandomMix(controller.randomMixes[0]);
        var commandRequest = fixture.requests[4];
        compare(commandRequest.options.playerId, "player1");
        compare(JSON.stringify(commandRequest.options.command), JSON.stringify([
            "material-skin-client", "rndmix", "act:play", "name:2TALL"
        ]));
        controller.playRandomMix(controller.randomMixes[0]);
        compare(fixture.requests.length, 5);
        respond(commandRequest, {});
        compare(fixture.requests.length, 6);
        controller.destroy();
    }

    function test_missingMaterialSkinDoesNotBreakSavedPlaylists() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.serverUrl = "http://server:9000";
        respond(fixture.requests[0], playersResult(1));
        respond(fixture.requests[1], statusResult(0));
        controller.ensurePlaylists();
        respond(fixture.requests[2], {
            count: 1,
            playlists_loop: [{ id: 42, playlist: "Saved" }]
        });
        failRequest(fixture.requests[3], "network");
        compare(controller.randomMixesSupported, false);
        compare(controller.randomMixesLoaded, true);
        compare(controller.randomMixesError, "network");
        compare(controller.randomMixes.length, 0);
        compare(controller.savedPlaylists.length, 1);
        compare(controller.playlistsError, "");
        controller.destroy();
    }

    function test_disconnectedPlayerReloadsQueueAfterReconnecting() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.serverUrl = "http://server:9000";
        respond(fixture.requests[0], playersResult(1));
        var disconnected = statusResult(1);
        disconnected.player_connected = 0;
        respond(fixture.requests[1], disconnected);
        compare(controller.queueLoaded, false);
        compare(controller.playerCommandAvailable, false);

        controller.loadStatus(false);
        respond(fixture.requests[2], statusResult(1));
        compare(fixture.requests.length, 4);
        compare(fixture.requests[3].options.command[0], "status");
        compare(fixture.requests[3].options.command[1], 0);
        respond(fixture.requests[3], queuePage(0, 1, 1));
        compare(controller.queueLoaded, true);
        compare(controller.queue.length, 1);
        controller.destroy();
    }

    function test_serverChangeKeepsConfiguredPlayerUntilPlayersArrive() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.configuredPlayerId = "player1";
        controller.serverUrl = "http://server:9000";
        respond(fixture.requests[0], playersResult(1));
        respond(fixture.requests[1], statusResult(0));
        compare(controller.selectedPlayerId, "player1");

        controller.serverUrl = "http://other:9000";
        compare(controller.selectedPlayerId, "player1");
        compare(fixture.requests.length, 3);
        respond(fixture.requests[2], playersResult(1));
        compare(controller.selectedPlayerId, "player1");
        compare(fixture.requests.length, 4);
        controller.destroy();
    }

    function test_periodicRefreshDoesNotOverlapStatusOrCommands() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.serverUrl = "http://server:9000";
        respond(fixture.requests[0], playersResult(1));
        respond(fixture.requests[1], statusResult(1));
        respond(fixture.requests[2], queuePage(0, 1, 1));

        controller.active = true;
        compare(fixture.requests.length, 4);
        controller.refresh();
        compare(fixture.requests.length, 4);
        respond(fixture.requests[3], statusResult(1));

        controller.togglePlayback();
        compare(fixture.requests.length, 5);
        controller.refresh();
        compare(fixture.requests.length, 5);
        respond(fixture.requests[4], {});
        compare(fixture.requests.length, 6);
        controller.active = false;
        controller.destroy();
    }

    function test_savedPlaylistsLoadEveryPage() {
        var fixture = createController();
        var controller = fixture.controller;
        controller.serverUrl = "http://server:9000";
        respond(fixture.requests[0], playersResult(1));
        respond(fixture.requests[1], statusResult(0));
        controller.ensurePlaylists();

        var firstPage = [];
        for (var i = 0; i < 200; ++i) {
            firstPage.push({ id: i, playlist: "Playlist " + i });
        }
        respond(fixture.requests[2], { count: 201, playlists_loop: firstPage });
        respond(fixture.requests[3], { rndmix_loop: "" });
        compare(fixture.requests.length, 5);
        compare(fixture.requests[4].options.command[1], 200);
        respond(fixture.requests[4], {
            count: 201,
            playlists_loop: [{ id: 200, playlist: "Last" }]
        });
        compare(controller.savedPlaylists.length, 201);
        compare(controller.savedPlaylists[200].name, "Last");
        compare(controller.playlistsLoaded, true);
        controller.destroy();
    }
}
