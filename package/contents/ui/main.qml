pragma ComponentBehavior: Bound
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    preferredRepresentation: compactRepresentation
    switchWidth: Kirigami.Units.gridUnit * 12
    switchHeight: Kirigami.Units.gridUnit * 18

    compactRepresentation: CompactRepresentation {
        controller: lmsController
        onActivateRequested: root.expanded = !root.expanded
    }

    fullRepresentation: FullRepresentation {
        controller: lmsController
    }

    toolTipMainText: {
        var player = lmsController.findPlayer(lmsController.selectedPlayerId);
        return player ? player.name : i18n("Lyrion Control");
    }
    toolTipSubText: {
        var track = lmsController.status.currentTrack;
        return track && track.title ? track.title : "";
    }

    LmsController {
        id: lmsController
        serverUrl: Plasmoid.configuration.serverUrl
        configuredPlayerId: Plasmoid.configuration.selectedPlayerId
        refreshInterval: Plasmoid.configuration.refreshInterval
        requestTimeout: Plasmoid.configuration.requestTimeout
        active: root.expanded
        translate: function(text) { return i18n(text); }

        onSelectedPlayerIdChanged: {
            if (Plasmoid.configuration.selectedPlayerId !== selectedPlayerId) {
                Plasmoid.configuration.selectedPlayerId = selectedPlayerId;
            }
        }
    }

    MprisLauncher {
        enabled: Plasmoid.configuration.enableMpris
        serverUrl: lmsController.baseUrl || ""
        playerId: lmsController.selectedPlayerId
        interval: lmsController.refreshInterval
        timeout: lmsController.requestTimeout
        translate: function(text) { return i18n(text); }
        onErrorChanged: lmsController.mprisError = error
    }
}
