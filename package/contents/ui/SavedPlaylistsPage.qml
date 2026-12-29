pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

FocusScope {
    id: root

    property var controller
    property bool listsLoading: controller.playlistsLoading || controller.randomMixesLoading
    property var playlistEntries: {
        var mixes = controller.randomMixes;
        var playlists = controller.savedPlaylists;
        var supported = controller.randomMixesSupported;
        var entries = [];
        if (supported) {
            for (var i = 0; i < mixes.length; ++i) {
                entries.push({
                    kind: "random",
                    name: mixes[i].name,
                    mix: mixes[i].mix,
                    section: i18n("Random mixes")
                });
            }
        }
        for (var j = 0; j < playlists.length; ++j) {
            entries.push({
                kind: "saved",
                id: playlists[j].id,
                name: playlists[j].name,
                url: playlists[j].url,
                section: i18n("Saved playlists")
            });
        }
        return entries;
    }

    onVisibleChanged: {
        if (visible) {
            controller.ensurePlaylists();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: i18n("Playlists")
                font.bold: true
            }

            PlasmaComponents3.BusyIndicator {
                visible: root.listsLoading && root.playlistEntries.length > 0
                running: visible
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }

            PlasmaComponents3.ToolButton {
                icon.name: "view-refresh"
                enabled: root.controller.selectedPlayerId.length > 0 && !root.listsLoading
                Accessible.name: i18n("Refresh playlists")
                PlasmaComponents3.ToolTip.text: i18n("Refresh")
                PlasmaComponents3.ToolTip.visible: hovered
                onClicked: root.controller.refreshPlaylists()
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: root.controller.playlistsError.length > 0
            type: Kirigami.MessageType.Error
            text: root.controller.playlistsError
            actions: [
                Kirigami.Action {
                    text: i18n("Retry")
                    icon.name: "view-refresh"
                    onTriggered: root.controller.refreshPlaylists()
                }
            ]
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            PlasmaComponents3.ScrollView {
                anchors.fill: parent

                ListView {
                    id: playlistsView
                    clip: true
                    model: root.playlistEntries
                    boundsBehavior: Flickable.StopAtBounds
                    section.property: "section"
                    section.delegate: PlasmaComponents3.Label {
                        required property string section
                        width: playlistsView.width
                        text: section
                        font.bold: true
                        topPadding: Kirigami.Units.smallSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                    }
                    delegate: PlaylistDelegate {
                        required property var modelData
                        width: ListView.view.width
                        entry: modelData
                        controller: root.controller
                    }
                }
            }

            PlasmaComponents3.BusyIndicator {
                anchors.centerIn: parent
                visible: root.listsLoading && root.playlistEntries.length === 0
                running: visible
            }

            PlasmaComponents3.Label {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                visible: root.playlistEntries.length === 0 && !root.listsLoading
                         && root.controller.playlistsError.length === 0
                text: root.controller.selectedPlayerId.length === 0
                      ? i18n("Select player")
                      : root.controller.randomMixesSupported
                        ? i18n("There are no saved playlists or random mixes")
                        : i18n("There are no saved playlists on the server")
            }
        }
    }
}
