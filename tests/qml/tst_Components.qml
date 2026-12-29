import QtQuick
import QtTest
import "../../package/contents/ui" as Ui

TestCase {
    id: test
    name: "Components"

    Component {
        id: controllerComponent
        Ui.LmsController {}
    }

    Component {
        id: fullComponent
        Ui.FullRepresentation {}
    }

    Component {
        id: compactComponent
        Ui.CompactRepresentation {}
    }

    Component {
        id: configLoaderComponent
        Loader {
            source: "../../package/contents/ui/configGeneral.qml"
        }
    }

    Component {
        id: savedPlaylistsPageComponent
        Ui.SavedPlaylistsPage {}
    }

    function test_configurationPageCanBeLoaded() {
        var loader = configLoaderComponent.createObject(test);
        compare(loader.status, Loader.Ready);
        verify(loader.item);
        loader.item.cfg_serverUrl = "invalid://server";
        loader.item.cfg_serverUrl = "192.168.1.20:9000";
        loader.destroy();
    }

    function test_playlistPageBuildsRandomMixAndSavedSections() {
        var controller = controllerComponent.createObject(test);
        controller.randomMixes = [{ name: "2TALL", mix: "track" }];
        controller.randomMixesSupported = true;
        controller.savedPlaylists = [{ id: "42", name: "Saved", url: null }];
        var page = savedPlaylistsPageComponent.createObject(test, { controller: controller });
        compare(page.playlistEntries.length, 2);
        compare(page.playlistEntries[0].kind, "random");
        compare(page.playlistEntries[0].section, "Random mixes");
        compare(page.playlistEntries[1].kind, "saved");
        compare(page.playlistEntries[1].section, "Saved playlists");
        page.destroy();
        controller.destroy();
    }

    function test_fullRepresentationCanBeCreated() {
        var controller = controllerComponent.createObject(test);
        var full = fullComponent.createObject(test, { controller: controller });
        verify(full);
        compare(full.controller, controller);
        full.destroy();
        controller.destroy();
    }

    function test_compactRepresentationEmitsActivationSignal() {
        var controller = controllerComponent.createObject(test);
        var compact = compactComponent.createObject(test, { controller: controller });
        var activations = 0;
        compact.activateRequested.connect(function() { activations++; });
        compact.clicked(null);
        compare(activations, 1);
        compact.destroy();
        controller.destroy();
    }
}
