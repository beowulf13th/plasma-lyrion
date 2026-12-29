const test = require("node:test");
const assert = require("node:assert/strict");
const { loadQmlModule } = require("./helpers/loadQmlModule");

const formatters = loadQmlModule("package/contents/code/Formatters.js", [
    "normalizeBaseUrl",
    "formatDuration"
]);

test("normalizes server URLs", () => {
    assert.equal(formatters.normalizeBaseUrl(""), "");
    assert.equal(formatters.normalizeBaseUrl("  "), "");
    assert.equal(formatters.normalizeBaseUrl("192.168.1.20:9000/"), "http://192.168.1.20:9000");
    assert.equal(formatters.normalizeBaseUrl("https://music.example.test///"), "https://music.example.test");
    assert.equal(formatters.normalizeBaseUrl("HTTP://music.example.test:9000/lms/"), "http://music.example.test:9000/lms");
    assert.equal(formatters.normalizeBaseUrl("http://[::1]:9000/"), "http://[::1]:9000");
});

test("rejects invalid and non-HTTP server URLs", () => {
    for (const value of ["ftp://host", "javascript://host", "http://", "http://host:0", "http://host:65536", "http://host/path?x=1"]) {
        assert.equal(formatters.normalizeBaseUrl(value), null, value);
    }
});

test("formats track durations", () => {
    assert.equal(formatters.formatDuration(null), "");
    assert.equal(formatters.formatDuration("bad"), "");
    assert.equal(formatters.formatDuration(-1), "");
    assert.equal(formatters.formatDuration(0), "0:00");
    assert.equal(formatters.formatDuration("65.9"), "1:05");
    assert.equal(formatters.formatDuration(3723), "1:02:03");
});
