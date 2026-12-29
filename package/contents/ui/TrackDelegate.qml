import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../code/Formatters.js" as Formatters

PlasmaComponents3.ItemDelegate {
    id: root

    property var track
    property int position: 0
    property bool current: false
    property color foregroundColor: current ? Kirigami.Theme.highlightedTextColor
                                            : Kirigami.Theme.textColor

    highlighted: current
    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    implicitHeight: row.implicitHeight + topPadding + bottomPadding
    Accessible.name: "%1: %2".arg(position + 1).arg(track.title || i18n("Unknown track"))
    PlasmaComponents3.ToolTip.text: {
        var details = [track.title || i18n("Unknown track")];
        if (track.artist) {
            details.push(track.artist);
        }
        if (track.album) {
            details.push(track.album);
        }
        return details.join("\n");
    }
    PlasmaComponents3.ToolTip.visible: root.hovered

    contentItem: RowLayout {
        id: row
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            text: root.position + 1
            color: root.foregroundColor
            horizontalAlignment: Text.AlignRight
            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: root.track.title || i18n("Unknown track")
                color: root.foregroundColor
                elide: Text.ElideRight
                maximumLineCount: 1
                font.bold: root.current
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.track.artist
                color: root.foregroundColor
                opacity: 0.8
                elide: Text.ElideRight
                maximumLineCount: 1
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            }
        }

        PlasmaComponents3.Label {
            visible: text.length > 0
            text: Formatters.formatDuration(root.track.durationSeconds)
            color: root.foregroundColor
        }
    }
}
