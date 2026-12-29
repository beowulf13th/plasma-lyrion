import QtQuick
import QtQuick.Window
import "../../package/contents/ui" as Ui

Window {
    id: root

    visible: true
    width: 1
    height: 1

    property string address: Qt.application.arguments.length > 2
                             ? Qt.application.arguments[Qt.application.arguments.length - 2]
                             : ""
    property string mixName: Qt.application.arguments.length > 1
                             ? Qt.application.arguments[Qt.application.arguments.length - 1]
                             : ""
    property string initialMode: "unknown"
    property string phase: "initial"
    property var selectedMix: null
    property bool advanceScheduled: false

    function fail(code, message) {
        console.error("Random mix verification failed:", message);
        Qt.exit(code);
    }

    function ready() {
        return controller.playersLoaded && controller.selectedPlayerId.length > 0
                && controller.queueLoaded && controller.randomMixesLoaded
                && !controller.statusLoading && !controller.queueLoading
                && !controller.controlBusy;
    }

    function finish() {
        console.log(JSON.stringify({
            result: "ok",
            mix: selectedMix.name,
            finalMode: controller.status.mode,
            tracks: controller.queue.length
        }));
        Qt.exit(0);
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

    function advance() {
        if (controller.connectionError || controller.commandError || controller.queueError) {
            fail(1, controller.connectionError || controller.commandError || controller.queueError);
            return;
        }
        if (!ready()) {
            return;
        }

        if (phase === "initial") {
            for (var i = 0; i < controller.randomMixes.length; ++i) {
                if (controller.randomMixes[i].name === mixName) {
                    selectedMix = controller.randomMixes[i];
                    break;
                }
            }
            if (!selectedMix) {
                if (!controller.randomMixesSupported) {
                    var errorCodes = {
                        network: 9,
                        timeout: 10,
                        http: 11,
                        invalidJson: 12,
                        invalidResponse: 13
                    };
                    fail(errorCodes[controller.randomMixesError] || 7,
                         "Material Skin random mixes unavailable: " + controller.randomMixesError);
                } else if (mixName !== "2TALL") {
                    fail(8, "Unexpected command-line mix name: " + mixName);
                } else {
                    fail(2, "Named mix not found");
                }
                return;
            }
            initialMode = controller.status.mode;
            phase = "started";
            controller.playRandomMix(selectedMix);
            return;
        }

        if (phase === "started") {
            if (controller.status.mode !== "play" || controller.queue.length === 0) {
                fail(3, "Random mix did not start playback");
                return;
            }
            if (initialMode === "pause" || initialMode === "stop") {
                settleTimer.start();
            } else {
                finish();
            }
            return;
        }

        if (phase === "restorePause") {
            if (controller.status.mode !== "pause") {
                fail(4, "Could not restore pause mode");
                return;
            }
            finish();
        } else if (phase === "restoreStop") {
            if (controller.status.mode !== "stop") {
                fail(5, "Could not restore stop mode");
                return;
            }
            finish();
        }
    }

    Ui.LmsController {
        id: controller
        serverUrl: root.address
        onQueueLoadedChanged: {
            if (queueLoaded && !playlistsRequested) {
                ensurePlaylists();
            }
            root.scheduleAdvance();
        }
        onStatusLoadingChanged: root.scheduleAdvance()
        onQueueLoadingChanged: root.scheduleAdvance()
        onControlBusyChanged: root.scheduleAdvance()
        onRandomMixesLoadedChanged: root.scheduleAdvance()
        onConnectionErrorChanged: root.scheduleAdvance()
        onCommandErrorChanged: root.scheduleAdvance()
        onQueueErrorChanged: root.scheduleAdvance()
    }

    Timer {
        id: settleTimer
        interval: 750
        onTriggered: {
            if (root.initialMode === "pause") {
                root.phase = "restorePause";
                controller.togglePlayback();
            } else {
                root.phase = "restoreStop";
                controller.runCommand(["stop"], "Could not restore stop mode");
            }
        }
    }

    Timer {
        interval: 60000
        running: true
        onTriggered: root.fail(6, "Timeout")
    }
}
