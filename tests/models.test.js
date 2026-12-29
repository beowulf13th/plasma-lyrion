const test = require("node:test");
const assert = require("node:assert/strict");
const { fixture, loadQmlModule } = require("./helpers/loadQmlModule");

const models = loadQmlModule("package/contents/code/LmsModels.js", [
    "parsePlayers",
    "parsePlayerStatus",
    "parseQueuePage",
    "parseSavedPlaylists",
    "savedPlaylistTotal",
    "parseRandomMixes",
    "nextPageStart",
    "statusMarker",
    "queueSignature",
    "isContextCurrent"
]);

test("parses players and their availability", () => {
    const players = models.parsePlayers(fixture("players.json").result);
    assert.equal(players.length, 2);
    assert.equal(players[0].id, "ea:b7:c0:2b:04:78");
    assert.equal(players[0].name, "SqueezeLite");
    assert.equal(players[0].model, "SqueezeLite");
    assert.equal(players[0].connected, true);
    assert.equal(players[1].connected, false);
});

test("parses numeric and numeric-string player status fields", () => {
    const status = models.parsePlayerStatus(fixture("status.json").result);
    assert.equal(status.mode, "play");
    assert.equal(status.connected, true);
    assert.equal(status.currentIndex, 10);
    assert.equal(status.trackCount, 21);
    assert.equal(status.playlistTimestamp, 1798470990.01711);
    assert.equal(status.currentTrack.id, "226404");
    assert.equal(status.currentTrack.title, "Take Hold Of The Flame");
    assert.equal(status.currentTrack.isCurrent, true);

    const stringStatus = models.parsePlayerStatus({
        mode: "pause",
        player_connected: "0",
        playlist_cur_index: "4",
        playlist_tracks: "8",
        playlist_timestamp: "99.5"
    });
    assert.equal(stringStatus.mode, "pause");
    assert.equal(stringStatus.connected, false);
    assert.equal(stringStatus.currentIndex, 4);
    assert.equal(stringStatus.trackCount, 8);
    assert.equal(stringStatus.playlistTimestamp, 99.5);
    assert.equal(stringStatus.currentTrack, null);
});

test("parses queue entries with missing stream metadata", () => {
    const page = models.parseQueuePage(fixture("queue.json").result, 0, 1);
    assert.equal(page.rawCount, 3);
    assert.equal(page.totalCount, 3);
    assert.equal(page.tracks[0].title, "Первая композиция");
    assert.equal(page.tracks[0].durationSeconds, 65.9);
    assert.equal(page.tracks[1].id, null);
    assert.equal(page.tracks[1].artist, "");
    assert.equal(page.tracks[1].album, "");
    assert.equal(page.tracks[1].durationSeconds, null);
    assert.equal(page.tracks[1].isCurrent, true);
    assert.equal(page.tracks[2].durationSeconds, 3723);
});

test("parses saved playlists and preserves server order", () => {
    const result = fixture("playlists.json").result;
    const playlists = models.parseSavedPlaylists(result);
    assert.equal(models.savedPlaylistTotal(result), 2);
    assert.equal(playlists[0].id, "217048");
    assert.equal(playlists[0].name, "liked");
    assert.equal(playlists[1].name, "Музыка & джаз");
    assert.equal(playlists[1].url, "file:///music/Музыка & джаз.m3u");
});

test("parses Material Skin random mixes and preserves server order", () => {
    const mixes = models.parseRandomMixes(fixture("random-mixes.json").result);
    assert.equal(mixes.length, 2);
    assert.equal(mixes[0].name, "2TALL");
    assert.equal(mixes[0].mix, "track");
    assert.equal(mixes[1].name, "Вечерний микс");
    assert.equal(mixes[1].mix, "albums");
    assert.equal(models.parseRandomMixes({ rndmix_loop: "" }).length, 0);
});

test("calculates pagination from the actual number of received entries", () => {
    assert.equal(models.nextPageStart(200, 200, 450, 200), 200);
    assert.equal(models.nextPageStart(400, 200, 450, 200), 400);
    assert.equal(models.nextPageStart(450, 50, 450, 200), -1);
    assert.equal(models.nextPageStart(20, 20, null, 200), -1);
    assert.equal(models.nextPageStart(0, 0, 200, 200), -1);
    assert.equal(models.nextPageStart(200, 200, 200, 200), -1);
});

test("builds markers and queue signatures", () => {
    assert.equal(models.statusMarker({ playlistTimestamp: null }), "");
    assert.equal(models.statusMarker({ playlistTimestamp: 12.5, trackCount: 3, currentIndex: 1 }), "12.5:3:1");
    const page = models.parseQueuePage(fixture("queue.json").result, 0, 1);
    assert.equal(models.queueSignature(page.tracks, 1), models.queueSignature(page.tracks, 1));
    assert.notEqual(models.queueSignature(page.tracks, 1), models.queueSignature(page.tracks, 2));
});

test("rejects a response from the previous player or server generation", () => {
    const context = { generation: 2, baseUrl: "http://server:9000", playerId: "one" };
    assert.equal(models.isContextCurrent(context, { generation: 2, baseUrl: "http://server:9000", playerId: "one" }), true);
    assert.equal(models.isContextCurrent(context, { generation: 3, baseUrl: "http://server:9000", playerId: "one" }), false);
    assert.equal(models.isContextCurrent(context, { generation: 2, baseUrl: "http://server:9000", playerId: "two" }), false);
    assert.equal(models.isContextCurrent(context, { generation: 2, baseUrl: "http://other:9000", playerId: "one" }), false);
});
