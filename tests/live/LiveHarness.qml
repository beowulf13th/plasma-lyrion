import QtQuick
import QtQuick.Window
import "../../package/contents/ui" as Ui

Window {
    id: root

    visible: true
    width: 1
    height: 1

    property string address: Qt.application.arguments.length > 1
                             ? Qt.application.arguments[Qt.application.arguments.length - 1]
                             : ""

    function fail(message) {
        console.error("Live Lyrion verification failed:", message);
        Qt.exit(1);
    }

    function verify() {
        if (controller.connectionState === "error") {
            fail(controller.connectionError);
            return;
        }
        if (!controller.queueLoaded || controller.statusLoading) {
            return;
        }
        if (controller.players.length < 1) {
            fail("No players returned");
            return;
        }
        if (!controller.selectedPlayerId) {
            fail("The single connected player was not selected");
            return;
        }
        if (controller.queue.length !== controller.status.trackCount) {
            fail("Queue length does not match playlist_tracks");
            return;
        }
        if (!controller.playlistsRequested) {
            controller.ensurePlaylists();
            return;
        }
        if (!controller.playlistsLoaded || !controller.randomMixesLoaded) {
            return;
        }

        console.log(JSON.stringify({
            players: controller.players.length,
            selectedPlayer: controller.selectedPlayerId,
            mode: controller.status.mode,
            tracks: controller.queue.length,
            savedPlaylists: controller.savedPlaylists.length,
            randomMixes: controller.randomMixes.length
        }));
        Qt.exit(0);
    }

    Ui.LmsController {
        id: controller
        serverUrl: root.address
        onQueueLoadedChanged: root.verify()
        onStatusLoadingChanged: root.verify()
        onPlaylistsLoadedChanged: root.verify()
        onRandomMixesLoadedChanged: root.verify()
        onConnectionStateChanged: root.verify()
    }

    Timer {
        interval: 20000
        running: true
        onTriggered: root.fail("Timeout")
    }
}
