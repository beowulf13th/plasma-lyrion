import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

PlasmaComponents3.ItemDelegate {
    id: root

    property var entry
    property var controller

    function mixTypeName() {
        if (entry.kind !== "random") {
            return "";
        }
        if (entry.mix === "track" || entry.mix === "tracks") {
            return i18n("Tracks");
        }
        if (entry.mix === "album" || entry.mix === "albums") {
            return i18n("Albums");
        }
        if (entry.mix === "contributor" || entry.mix === "contributors"
                || entry.mix === "artists") {
            return i18n("Artists");
        }
        if (entry.mix === "year") {
            return i18n("Years");
        }
        if (entry.mix === "work" || entry.mix === "works") {
            return i18n("Works");
        }
        return "";
    }

    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    implicitHeight: row.implicitHeight + topPadding + bottomPadding
    PlasmaComponents3.ToolTip.text: entry.name || i18n("Unnamed playlist")
    PlasmaComponents3.ToolTip.visible: root.hovered

    contentItem: RowLayout {
        id: row
        spacing: Kirigami.Units.smallSpacing

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: root.entry.name || i18n("Unnamed playlist")
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            PlasmaComponents3.Label {
                visible: text.length > 0
                text: root.mixTypeName()
                opacity: 0.8
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            }
        }

        PlasmaComponents3.ToolButton {
            icon.name: "media-playback-start"
            enabled: root.controller.playerCommandAvailable
            Accessible.name: i18n("Replace current queue and play %1").arg(root.entry.name)
            PlasmaComponents3.ToolTip.text: root.entry.kind === "random"
                    ? i18n("Replace current queue and start random mix")
                    : i18n("Replace current queue and play")
            PlasmaComponents3.ToolTip.visible: hovered
            onClicked: {
                if (root.entry.kind === "random") {
                    root.controller.playRandomMix(root.entry);
                } else {
                    root.controller.playSavedPlaylist(root.entry);
                }
            }
        }
    }
}
