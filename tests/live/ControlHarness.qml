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
    property string phase: "initial"
    property string initialMode: "unknown"
    property int returnIndex: -1
    property int expectedIndex: -1
    property var selectedPlaylist: null
    property bool advanceScheduled: false
    property string settledPhase: ""

    function fail(message) {
        console.error("Live control verification failed in phase", phase, message);
        var phaseCodes = {
            initial: 10,
            ensurePlaying: 11,
            pause: 12,
            resume: 13,
            next: 14,
            previous: 15,
            returnPrevious: 16,
            returnNext: 17,
            startPlaylistPlaying: 18,
            waitPlaylistPlaying: 19,
            pauseForPlaylist: 20,
            waitPlaylistPaused: 21,
            stopForPlaylist: 22,
            waitPlaylistStopped: 23,
            restorePause: 24,
            restoreStop: 25,
            pauseAfterSettle: 26,
            stopAfterSettle: 27,
            restorePauseAfterSettle: 28
        };
        Qt.exit(phaseCodes[phase] || 2);
    }

    function ready() {
        return controller.playersLoaded && controller.selectedPlayerId.length > 0
                && controller.queueLoaded && !controller.statusLoading
                && !controller.queueLoading && !controller.controlBusy;
    }

    function scheduleAdvance() {
        if (advanceScheduled) {
            return;
        }
        advanceScheduled = true;
        Qt.callLater(function() {
            advanceScheduled = false;
            advance();
        });
    }

    function verifyIndex(expected, nextPhase) {
        if (controller.status.currentIndex !== expected) {
            fail("Unexpected track index " + controller.status.currentIndex
                 + ", expected " + expected);
            return;
        }
        phase = nextPhase;
        scheduleAdvance();
    }

    function settle(nextPhase) {
        settledPhase = nextPhase;
        phase = "settling";
        settleTimer.start();
    }

    function finish() {
        console.log(JSON.stringify({
            result: "ok",
            initialMode: initialMode,
            finalMode: controller.status.mode,
            playlist: selectedPlaylist.name,
            tracks: controller.queue.length
        }));
        Qt.exit(0);
    }

    function advance() {
        if (controller.connectionError || controller.commandError || controller.queueError) {
            fail(controller.connectionError || controller.commandError || controller.queueError);
            return;
        }

        if (phase === "initial") {
            if (!controller.playersLoaded || controller.statusLoading || !controller.queueLoaded) {
                return;
            }
            initialMode = controller.status.mode;
            if (!controller.playlistsRequested) {
                controller.ensurePlaylists();
                return;
            }
            if (!controller.playlistsLoaded) {
                return;
            }
            if (controller.savedPlaylists.length === 0) {
                fail("No saved playlist available");
                return;
            }
            selectedPlaylist = controller.savedPlaylists[0];
            phase = "ensurePlaying";
            scheduleAdvance();
            return;
        }

        if (!ready()) {
            return;
        }

        switch (phase) {
        case "ensurePlaying":
            if (controller.status.mode !== "play") {
                controller.togglePlayback();
            } else {
                phase = "pause";
                controller.togglePlayback();
            }
            break;
        case "pause":
            if (controller.status.mode !== "pause") {
                fail("Pause command did not produce pause mode");
                return;
            }
            phase = "resume";
            controller.togglePlayback();
            break;
        case "resume":
            if (controller.status.mode !== "play") {
                fail("Resume command did not produce play mode");
                return;
            }
            returnIndex = controller.status.currentIndex;
            if (controller.status.trackCount > 1) {
                if (returnIndex < controller.status.trackCount - 1) {
                    expectedIndex = returnIndex + 1;
                    phase = "next";
                    controller.nextTrack();
                } else {
                    expectedIndex = returnIndex - 1;
                    phase = "previous";
                    controller.previousTrack();
                }
            } else {
                phase = "startPlaylistPlaying";
                scheduleAdvance();
            }
            break;
        case "next":
            if (controller.status.currentIndex !== expectedIndex) {
                fail("Next command did not advance the track");
                return;
            }
            expectedIndex = returnIndex;
            phase = "returnPrevious";
            controller.previousTrack();
            break;
        case "previous":
            if (controller.status.currentIndex !== expectedIndex) {
                fail("Previous command did not move the track back");
                return;
            }
            expectedIndex = returnIndex;
            phase = "returnNext";
            controller.nextTrack();
            break;
        case "returnPrevious":
            verifyIndex(expectedIndex, "startPlaylistPlaying");
            break;
        case "returnNext":
            verifyIndex(expectedIndex, "startPlaylistPlaying");
            break;
        case "startPlaylistPlaying":
            phase = "waitPlaylistPlaying";
            controller.playSavedPlaylist(selectedPlaylist);
            break;
        case "waitPlaylistPlaying":
            if (controller.status.mode !== "play") {
                fail("Playlist did not start from play mode");
                return;
            }
            settle("pauseAfterSettle");
            break;
        case "settling":
            break;
        case "pauseAfterSettle":
            phase = "pauseForPlaylist";
            controller.togglePlayback();
            break;
        case "pauseForPlaylist":
            if (controller.status.mode !== "pause") {
                fail("Could not pause before playlist restart");
                return;
            }
            phase = "waitPlaylistPaused";
            controller.playSavedPlaylist(selectedPlaylist);
            break;
        case "waitPlaylistPaused":
            if (controller.status.mode !== "play") {
                fail("Playlist did not start from pause mode");
                return;
            }
            settle("stopAfterSettle");
            break;
        case "stopAfterSettle":
            phase = "stopForPlaylist";
            controller.runCommand(["stop"], "Could not stop for integration verification");
            break;
        case "stopForPlaylist":
            if (controller.status.mode !== "stop") {
                fail("Stop command did not produce stop mode");
                return;
            }
            phase = "waitPlaylistStopped";
            controller.playSavedPlaylist(selectedPlaylist);
            break;
        case "waitPlaylistStopped":
            if (controller.status.mode !== "play") {
                fail("Playlist did not start from stop mode");
                return;
            }
            if (initialMode === "pause") {
                settle("restorePauseAfterSettle");
            } else if (initialMode === "stop") {
                phase = "restoreStop";
                controller.runCommand(["stop"], "Could not restore stop mode");
            } else {
                finish();
            }
            break;
        case "restorePauseAfterSettle":
            phase = "restorePause";
            controller.togglePlayback();
            break;
        case "restorePause":
            if (controller.status.mode !== "pause") {
                fail("Could not restore pause mode");
                return;
            }
            finish();
            break;
        case "restoreStop":
            if (controller.status.mode !== "stop") {
                fail("Could not restore stop mode");
                return;
            }
            finish();
            break;
        }
    }

    Ui.LmsController {
        id: controller
        serverUrl: root.address
        onStatusLoadingChanged: root.scheduleAdvance()
        onQueueLoadingChanged: root.scheduleAdvance()
        onQueueLoadedChanged: root.scheduleAdvance()
        onControlBusyChanged: root.scheduleAdvance()
        onPlaylistsLoadedChanged: root.scheduleAdvance()
        onConnectionErrorChanged: root.scheduleAdvance()
        onCommandErrorChanged: root.scheduleAdvance()
        onQueueErrorChanged: root.scheduleAdvance()
    }

    Timer {
        id: settleTimer
        interval: 750
        repeat: false
        onTriggered: {
            root.phase = root.settledPhase;
            root.scheduleAdvance();
        }
    }

    Timer {
        interval: 90000
        running: true
        onTriggered: root.fail("Timeout")
    }
}
