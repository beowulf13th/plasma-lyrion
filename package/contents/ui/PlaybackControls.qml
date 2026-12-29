import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

RowLayout {
    id: root

    property var controller

    spacing: Kirigami.Units.largeSpacing

    Item { Layout.fillWidth: true }

    PlasmaComponents3.ToolButton {
        icon.name: "media-skip-backward"
        enabled: root.controller.transportEnabled
        implicitWidth: Kirigami.Units.gridUnit * 2.5
        implicitHeight: Kirigami.Units.gridUnit * 2.5
        Accessible.name: i18n("Previous track")
        PlasmaComponents3.ToolTip.text: i18n("Previous track")
        PlasmaComponents3.ToolTip.visible: hovered
        onClicked: root.controller.previousTrack()
    }

    PlasmaComponents3.ToolButton {
        icon.name: root.controller.status.mode === "play" ? "media-playback-pause"
                                                      : "media-playback-start"
        enabled: root.controller.playPauseEnabled
        implicitWidth: Kirigami.Units.gridUnit * 3
        implicitHeight: Kirigami.Units.gridUnit * 3
        Accessible.name: root.controller.status.mode === "play" ? i18n("Pause") : i18n("Play")
        PlasmaComponents3.ToolTip.text: root.controller.status.mode === "play" ? i18n("Pause")
                                                                          : i18n("Play")
        PlasmaComponents3.ToolTip.visible: hovered
        onClicked: root.controller.togglePlayback()
    }

    PlasmaComponents3.ToolButton {
        icon.name: "media-skip-forward"
        enabled: root.controller.transportEnabled
        implicitWidth: Kirigami.Units.gridUnit * 2.5
        implicitHeight: Kirigami.Units.gridUnit * 2.5
        Accessible.name: i18n("Next track")
        PlasmaComponents3.ToolTip.text: i18n("Next track")
        PlasmaComponents3.ToolTip.visible: hovered
        onClicked: root.controller.nextTrack()
    }

    Item { Layout.fillWidth: true }
}
