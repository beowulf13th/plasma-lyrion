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

    Ui.LmsController {
        id: controller
        serverUrl: root.address
    }

    Ui.MprisLauncher {
        id: launcher
        enabled: true
        serverUrl: controller.baseUrl || ""
        playerId: controller.selectedPlayerId
        interval: controller.refreshInterval
        timeout: controller.requestTimeout
        onErrorChanged: {
            if (error) {
                Qt.exit(1);
            }
        }
    }

    Timer {
        interval: 15000
        running: true
        onTriggered: launcher.enabled = false
    }

    Timer {
        interval: 20000
        running: true
        onTriggered: Qt.exit(0)
    }
}
