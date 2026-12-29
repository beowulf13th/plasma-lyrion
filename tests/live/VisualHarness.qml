import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import "../../package/contents/ui" as Ui

Window {
    id: root

    visible: true
    width: 500
    height: 600
    color: Kirigami.Theme.backgroundColor

    property string address: Qt.application.arguments.length > 2
                             ? Qt.application.arguments[Qt.application.arguments.length - 2]
                             : ""
    property string output: Qt.application.arguments.length > 1
                            ? Qt.application.arguments[Qt.application.arguments.length - 1]
                            : ""
    property bool renderScheduled: false

    function prepare() {
        if (!controller.queueLoaded || controller.statusLoading) {
            return;
        }
        if (!controller.playlistsRequested) {
            controller.ensurePlaylists();
            return;
        }
        if (!controller.playlistsLoaded || renderScheduled) {
            return;
        }
        renderScheduled = true;
        renderTimer.start();
    }

    Ui.LmsController {
        id: controller
        serverUrl: root.address
        onQueueLoadedChanged: root.prepare()
        onStatusLoadingChanged: root.prepare()
        onPlaylistsLoadedChanged: root.prepare()
        onConnectionStateChanged: {
            if (connectionState === "error") {
                Qt.exit(1);
            }
        }
    }

    Ui.FullRepresentation {
        id: full
        anchors.fill: parent
        controller: controller
    }

    Timer {
        id: renderTimer
        interval: 500
        onTriggered: {
            full.grabToImage(function(result) {
                if (!result.saveToFile(root.output)) {
                    Qt.exit(1);
                    return;
                }
                Qt.exit(0);
            });
        }
    }

    Timer {
        interval: 20000
        running: true
        onTriggered: Qt.exit(1)
    }
}
