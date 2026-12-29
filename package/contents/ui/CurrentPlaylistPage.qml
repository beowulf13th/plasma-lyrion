pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

FocusScope {
    id: root

    property var controller

    function revealCurrent() {
        if (visible && controller.status.currentIndex >= 0
                && controller.status.currentIndex < queueView.count) {
            queueView.positionViewAtIndex(controller.status.currentIndex, ListView.Contain);
        }
    }

    onVisibleChanged: {
        if (visible) {
            Qt.callLater(revealCurrent);
        }
    }

    Connections {
        target: root.controller
        function onQueueLoadedChanged() {
            if (root.controller.queueLoaded) {
                Qt.callLater(root.revealCurrent);
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: i18n("Current playlist")
                font.bold: true
            }

            PlasmaComponents3.BusyIndicator {
                visible: root.controller.queueLoading && root.controller.queue.length > 0
                running: visible
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }

            PlasmaComponents3.ToolButton {
                icon.name: "view-refresh"
                enabled: root.controller.selectedPlayerId.length > 0
                         && !root.controller.queueLoading
                Accessible.name: i18n("Refresh current playlist")
                PlasmaComponents3.ToolTip.text: i18n("Refresh")
                PlasmaComponents3.ToolTip.visible: hovered
                onClicked: root.controller.refreshQueue()
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: root.controller.queueError.length > 0
            type: Kirigami.MessageType.Error
            text: root.controller.queueError
            actions: [
                Kirigami.Action {
                    text: i18n("Retry")
                    icon.name: "view-refresh"
                    onTriggered: root.controller.refreshQueue()
                }
            ]
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            PlasmaComponents3.ScrollView {
                anchors.fill: parent

                ListView {
                    id: queueView
                    clip: true
                    model: root.controller.queue
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: TrackDelegate {
                        required property var modelData
                        required property int index
                        width: ListView.view.width
                        track: modelData
                        position: index
                        current: index === root.controller.status.currentIndex
                    }
                }
            }

            PlasmaComponents3.BusyIndicator {
                anchors.centerIn: parent
                visible: root.controller.queueLoading && root.controller.queue.length === 0
                running: visible
            }

            PlasmaComponents3.Label {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                visible: root.controller.queue.length === 0
                         && !root.controller.queueLoading
                         && root.controller.queueError.length === 0
                text: root.controller.selectedPlayerId.length === 0
                      ? i18n("Select player")
                      : i18n("Current playlist is empty")
            }
        }
    }
}
