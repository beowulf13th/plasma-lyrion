import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import "../code/Formatters.js" as Formatters

KCM.SimpleKCM {
    property alias cfg_serverUrl: serverUrlField.text
    property alias cfg_refreshInterval: refreshIntervalField.value
    property alias cfg_requestTimeout: requestTimeoutField.value
    property alias cfg_enableMpris: enableMprisField.checked

    Kirigami.FormLayout {
        Controls.TextField {
            id: serverUrlField
            Kirigami.FormData.label: i18n("Server address:")
            placeholderText: "http://192.168.1.20:9000"
            inputMethodHints: Qt.ImhUrlCharactersOnly
            Accessible.name: i18n("Lyrion server address")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: serverUrlField.text.trim().length > 0
                     && Formatters.normalizeBaseUrl(serverUrlField.text) === null
            type: Kirigami.MessageType.Error
            text: i18n("Enter a valid HTTP or HTTPS server address.")
        }

        Controls.SpinBox {
            id: refreshIntervalField
            Kirigami.FormData.label: i18n("Polling interval (ms):")
            from: 1000
            to: 10000
            stepSize: 500
            editable: true
        }

        Controls.SpinBox {
            id: requestTimeoutField
            Kirigami.FormData.label: i18n("Request timeout (ms):")
            from: 2000
            to: 15000
            stepSize: 500
            editable: true
        }

        Controls.CheckBox {
            id: enableMprisField
            Kirigami.FormData.label: i18n("Media keys:")
            text: i18n("Integrate with KDE media keys (MPRIS)")
        }

        Controls.Label {
            Layout.fillWidth: true
            text: i18n("Requires the lyrioncontrol-mpris helper.")
            wrapMode: Text.WordWrap
            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            opacity: 0.8
        }
    }
}
