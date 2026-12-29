const test = require("node:test");
const assert = require("node:assert/strict");
const { loadQmlModule } = require("./helpers/loadQmlModule");

const client = loadQmlModule("package/contents/code/LmsClient.js", [
    "buildRequestBody",
    "parseRpcResponse"
]);

test("builds a JSON-RPC request without encoding command arguments", () => {
    const body = JSON.parse(client.buildRequestBody("player:1", ["playlistcontrol", "cmd:load", "playlist_id:42"]));
    assert.deepEqual(body, {
        id: 1,
        method: "slim.request",
        params: ["player:1", ["playlistcontrol", "cmd:load", "playlist_id:42"]]
    });
});

test("builds global requests with an empty player ID", () => {
    const body = JSON.parse(client.buildRequestBody("", ["players", 0, 100]));
    assert.deepEqual(body.params, ["", ["players", 0, 100]]);
});

test("accepts valid JSON-RPC responses", () => {
    const response = client.parseRpcResponse(200, JSON.stringify({ result: { count: 0 } }));
    assert.equal(response.error, null);
    assert.equal(JSON.stringify(response.result), JSON.stringify({ count: 0 }));
});

test("classifies HTTP, JSON and missing-result errors", () => {
    assert.equal(client.parseRpcResponse(503, "").error.type, "http");
    assert.equal(client.parseRpcResponse(200, "not json").error.type, "invalidJson");
    assert.equal(client.parseRpcResponse(200, "{}").error.type, "invalidResponse");
    assert.equal(client.parseRpcResponse(200, "null").error.type, "invalidResponse");
});

function createHttpHarness() {
    function FakeXMLHttpRequest() {
        FakeXMLHttpRequest.instance = this;
        this.readyState = 0;
        this.status = 0;
        this.responseText = "";
        this.aborted = false;
    }
    FakeXMLHttpRequest.DONE = 4;
    FakeXMLHttpRequest.prototype.open = function(method, url, async) {
        this.method = method;
        this.url = url;
        this.async = async;
    };
    FakeXMLHttpRequest.prototype.setRequestHeader = function(name, value) {
        this.header = { name, value };
    };
    FakeXMLHttpRequest.prototype.send = function(body) {
        this.body = body;
    };
    FakeXMLHttpRequest.prototype.abort = function() {
        this.aborted = true;
    };

    const module = loadQmlModule("package/contents/code/LmsClient.js", ["request"], {
        XMLHttpRequest: FakeXMLHttpRequest
    });
    const harness = {
        module,
        timeoutCallback: null,
        stopped: false,
        destroyed: false,
        timerFactory(interval, callback) {
            harness.timeoutCallback = callback;
            harness.interval = interval;
            return {
                start() {},
                stop() { harness.stopped = true; },
                destroy() { harness.destroyed = true; }
            };
        }
    };
    harness.send = function(callback) {
        var handle = module.request({
            baseUrl: "http://server:9000",
            playerId: "player",
            command: ["status", "-", 1],
            timeoutMs: 5000,
            timerFactory: harness.timerFactory,
            callback
        });
        harness.xhr = FakeXMLHttpRequest.instance;
        return handle;
    };
    harness.complete = function(status, body) {
        const xhr = FakeXMLHttpRequest.instance;
        xhr.status = status;
        xhr.responseText = body;
        xhr.readyState = FakeXMLHttpRequest.DONE;
        if (xhr.onreadystatechange) {
            xhr.onreadystatechange();
        }
    };
    return harness;
}

test("sends an asynchronous POST and returns the parsed result", () => {
    const harness = createHttpHarness();
    const calls = [];
    harness.send((error, result) => calls.push({ error, result }));
    assert.equal(harness.xhr.method, "POST");
    assert.equal(harness.xhr.url, "http://server:9000/jsonrpc.js");
    assert.equal(harness.xhr.async, true);
    assert.deepEqual(harness.xhr.header, { name: "Content-Type", value: "application/json" });
    assert.deepEqual(JSON.parse(harness.xhr.body).params, ["player", ["status", "-", 1]]);

    harness.complete(200, JSON.stringify({ result: { count: 3 } }));
    assert.equal(calls.length, 1);
    assert.equal(calls[0].error, null);
    assert.equal(calls[0].result.count, 3);
    assert.equal(harness.destroyed, true);
});

test("maps an empty HTTP status to a network error", () => {
    const harness = createHttpHarness();
    const calls = [];
    harness.send((error) => calls.push(error));
    harness.complete(0, "");
    assert.equal(calls.length, 1);
    assert.equal(calls[0].type, "network");
});

test("times out and aborts a request only once", () => {
    const harness = createHttpHarness();
    const calls = [];
    harness.send((error) => calls.push(error));
    harness.timeoutCallback();
    harness.timeoutCallback();
    assert.equal(calls.length, 1);
    assert.equal(calls[0].type, "timeout");
    assert.equal(harness.interval, 5000);
    assert.equal(harness.destroyed, true);
});

test("explicit cancellation returns an aborted error", () => {
    const harness = createHttpHarness();
    const calls = [];
    const handle = harness.send((error) => calls.push(error));
    handle.abort();
    handle.abort();
    assert.equal(calls.length, 1);
    assert.equal(calls[0].type, "aborted");
    assert.equal(harness.destroyed, true);
});
