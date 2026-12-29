import QtQuick
import org.kde.kirigami as Kirigami

MouseArea {
    id: root

    property var controller
    signal activateRequested()

    implicitWidth: Kirigami.Units.iconSizes.small
    implicitHeight: Kirigami.Units.iconSizes.small
    hoverEnabled: true
    Accessible.role: Accessible.Button
    Accessible.name: i18n("Open Lyrion Control")
    onClicked: activateRequested()

    Kirigami.Icon {
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height)
        height: width
        source: "audio-headphones"
    }
}
