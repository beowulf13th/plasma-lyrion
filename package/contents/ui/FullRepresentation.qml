import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

FocusScope {
    id: root

    property var controller

    implicitWidth: Kirigami.Units.gridUnit * 25
    implicitHeight: Kirigami.Units.gridUnit * 29
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight

    function trackTitle() {
        var track = controller.status.currentTrack;
        return track && track.title ? track.title : i18n("Unknown track");
    }

    function trackDetails() {
        var track = controller.status.currentTrack;
        if (!track) {
            return "";
        }
        return [track.artist, track.album].filter(function(value) {
            return value && value.length > 0;
        }).join(" — ");
    }

    function playbackState() {
        if (controller.status.mode === "play") {
            return i18n("Playing");
        }
        if (controller.status.mode === "pause") {
            return i18n("Paused");
        }
        if (controller.status.mode === "stop") {
            return i18n("Stopped");
        }
        return i18n("No data");
    }

    function statusText() {
        if (controller.commandError) {
            return controller.commandError;
        }
        if (controller.connectionError) {
            return controller.connectionError;
        }
        if (controller.mprisError) {
            return controller.mprisError;
        }
        if (controller.connectionState === "unconfigured") {
            return i18n("Set the Lyrion server address in the widget settings.");
        }
        if (controller.connectionState === "connecting") {
            return i18n("Connecting…");
        }
        if (controller.selectedPlayerId && !controller.selectedPlayerConnected) {
            return i18n("Player unavailable");
        }
        if (controller.connectionState === "connected") {
            return i18n("Connected");
        }
        return "";
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        PlayerSelector {
            Layout.fillWidth: true
            controller: root.controller
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: 0

            PlasmaComponents3.Label {
                id: titleLabel
                Layout.fillWidth: true
                text: root.trackTitle()
                font.bold: true
                elide: Text.ElideRight
                maximumLineCount: 1
                PlasmaComponents3.ToolTip.text: text
                PlasmaComponents3.ToolTip.visible: titleHover.hovered
                HoverHandler { id: titleHover }
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.trackDetails()
                elide: Text.ElideRight
                maximumLineCount: 1
                PlasmaComponents3.ToolTip.text: text
                PlasmaComponents3.ToolTip.visible: detailsHover.hovered
                HoverHandler { id: detailsHover }
            }

            PlasmaComponents3.Label {
                text: root.playbackState()
                opacity: 0.8
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            }
        }

        PlaybackControls {
            Layout.fillWidth: true
            controller: root.controller
        }

        PlasmaComponents3.TabBar {
            id: tabs
            Layout.fillWidth: true

            PlasmaComponents3.TabButton {
                text: i18n("Current playlist")
                Accessible.name: text
            }
            PlasmaComponents3.TabButton {
                text: i18n("Playlists")
                Accessible.name: text
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: tabs.currentIndex

            CurrentPlaylistPage {
                id: currentPlaylistPage
                controller: root.controller
            }
            SavedPlaylistsPage {
                controller: root.controller
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.BusyIndicator {
                visible: root.controller.controlBusy
                         || (root.controller.playersLoading && !root.controller.playersLoaded)
                running: visible
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: root.statusText()
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            }

            PlasmaComponents3.Button {
                visible: root.controller.connectionError.length > 0
                text: i18n("Retry")
                icon.name: "view-refresh"
                onClicked: root.controller.retry()
            }

            PlasmaComponents3.Button {
                visible: root.controller.connectionState === "unconfigured"
                text: i18n("Settings")
                icon.name: "configure"
                onClicked: {
                    var action = Plasmoid.internalAction("configure");
                    if (action) {
                        action.trigger();
                    }
                }
            }
        }
    }
}
