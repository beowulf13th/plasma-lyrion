pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasmoid

RowLayout {
    id: root

    property var controller

    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents3.ComboBox {
        id: playerCombo
        Layout.fillWidth: true
        implicitWidth: Kirigami.Units.gridUnit * 12
        implicitHeight: Kirigami.Units.gridUnit * 2
        model: root.controller.players
        textRole: "name"
        enabled: !root.controller.playersLoading
        currentIndex: {
            var list = root.controller.players;
            var selectedId = root.controller.selectedPlayerId;
            for (var i = 0; i < list.length; ++i) {
                if (list[i].id === selectedId) {
                    return i;
                }
            }
            return -1;
        }
        displayText: {
            if (currentIndex < 0 || currentIndex >= model.length) {
                return i18n("Select player");
            }
            var player = model[currentIndex];
            var name = player.name || i18n("Unnamed player");
            return player.connected ? name : name + " — " + i18n("Unavailable");
        }
        Accessible.name: i18n("Controlled Lyrion player")
        onActivated: index => {
            if (index >= 0 && index < model.length) {
                root.controller.selectPlayer(model[index].id);
            }
        }

        delegate: PlasmaComponents3.ItemDelegate {
            required property var modelData
            required property int index
            width: ListView.view.width
            highlighted: playerCombo.highlightedIndex === index
            text: (modelData.name || i18n("Unnamed player"))
                  + (modelData.connected ? "" : " — " + i18n("Unavailable"))
                  + (modelData.model ? "\n" + modelData.model : "")
        }
    }

    PlasmaComponents3.BusyIndicator {
        visible: root.controller.playersLoading
        running: visible
        Layout.preferredWidth: Kirigami.Units.iconSizes.small
        Layout.preferredHeight: Kirigami.Units.iconSizes.small
    }

    PlasmaComponents3.ToolButton {
        icon.name: "configure"
        Accessible.name: i18n("Open widget settings")
        PlasmaComponents3.ToolTip.text: i18n("Settings")
        PlasmaComponents3.ToolTip.visible: hovered
        onClicked: {
            var action = Plasmoid.internalAction("configure");
            if (action) {
                action.trigger();
            }
        }
    }
}
