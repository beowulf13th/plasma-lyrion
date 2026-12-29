.pragma library

function buildRequestBody(playerId, command, requestId) {
    return JSON.stringify({
        id: requestId === undefined ? 1 : requestId,
        method: "slim.request",
        params: [playerId, command]
    });
}

function parseRpcResponse(status, responseText) {
    if (status < 200 || status >= 300) {
        return { error: { type: "http", status: status }, result: null };
    }

    var body;
    try {
        body = JSON.parse(responseText);
    } catch (error) {
        return { error: { type: "invalidJson" }, result: null };
    }

    if (!body || !Object.prototype.hasOwnProperty.call(body, "result")
            || body.result === null || typeof body.result !== "object") {
        return { error: { type: "invalidResponse" }, result: null };
    }
    return { error: null, result: body.result };
}

function request(options) {
    var xhr = new XMLHttpRequest();
    var timer = null;
    var finished = false;

    function cleanup() {
        if (timer) {
            timer.stop();
            timer.destroy();
            timer = null;
        }
        xhr.onreadystatechange = null;
    }

    function finish(error, result) {
        if (finished) {
            return;
        }
        finished = true;
        cleanup();
        options.callback(error, result);
    }

    timer = options.timerFactory(options.timeoutMs, function() {
        finish({ type: "timeout" }, null);
        xhr.abort();
    });

    xhr.onreadystatechange = function() {
        if (xhr.readyState !== XMLHttpRequest.DONE || finished) {
            return;
        }
        var response = parseRpcResponse(xhr.status, xhr.responseText);
        if (response.error && response.error.type === "http" && xhr.status === 0) {
            response.error = { type: "network" };
        }
        finish(response.error, response.result);
    };

    try {
        xhr.open("POST", options.baseUrl + "/jsonrpc.js", true);
        xhr.setRequestHeader("Content-Type", "application/json");
        timer.start();
        xhr.send(buildRequestBody(options.playerId, options.command, options.requestId));
    } catch (error) {
        finish({ type: "network" }, null);
    }

    return {
        abort: function() {
            if (finished) {
                return;
            }
            finish({ type: "aborted" }, null);
            xhr.abort();
        }
    };
}
