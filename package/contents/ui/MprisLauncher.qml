import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

QtObject {
    id: root

    property bool enabled: false
    property string serverUrl: ""
    property string playerId: ""
    property int interval: 2000
    property int timeout: 5000
    property string error: ""
    property var translate: function(text) { return text; }
    readonly property string command: buildCommand()

    onCommandChanged: error = ""

    function quoteArgument(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'";
    }

    function buildCommand() {
        if (!enabled || !playerId || !serverUrl) {
            return "";
        }
        return [
            "lyrioncontrol-mpris",
            "--server", serverUrl,
            "--player", playerId,
            "--interval", interval,
            "--timeout", timeout
        ].map(quoteArgument).join(" ");
    }

    property var process: Plasma5Support.DataSource {
        engine: "executable"
        connectedSources: root.command.length > 0 ? [root.command] : []
        onNewData: (sourceName, data) => {
            if (data["exit code"] !== undefined) {
                root.error = Number(data["exit code"]) === 0 ? ""
                    : root.translate("Could not start the MPRIS helper. Check its installation.");
            }
        }
    }
}
