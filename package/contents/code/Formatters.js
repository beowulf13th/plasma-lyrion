.pragma library

function normalizeBaseUrl(value) {
    var input = value === undefined || value === null ? "" : String(value).trim();
    if (input.length === 0) {
        return "";
    }

    if (!/^[A-Za-z][A-Za-z0-9+.-]*:\/\//.test(input)) {
        input = "http://" + input;
    }

    var match = input.match(/^(https?):\/\/(\[[0-9A-Fa-f:.]+\]|[^\/\s:]+)(?::([0-9]+))?(\/[^\s?#]*)?$/i);
    if (!match) {
        return null;
    }

    if (match[3] !== undefined) {
        var port = Number(match[3]);
        if (!Number.isInteger(port) || port < 1 || port > 65535) {
            return null;
        }
    }

    var baseUrl = match[1].toLowerCase() + "://" + match[2]
            + (match[3] !== undefined ? ":" + match[3] : "")
            + (match[4] || "");
    return baseUrl.replace(/\/+$/, "");
}

function formatDuration(value) {
    if (value === undefined || value === null || value === "") {
        return "";
    }

    var seconds = Number(value);
    if (!Number.isFinite(seconds) || seconds < 0) {
        return "";
    }

    var total = Math.floor(seconds);
    var hours = Math.floor(total / 3600);
    var minutes = Math.floor((total % 3600) / 60);
    var remainingSeconds = total % 60;

    function pad(number) {
        return number < 10 ? "0" + number : String(number);
    }

    if (hours > 0) {
        return hours + ":" + pad(minutes) + ":" + pad(remainingSeconds);
    }
    return minutes + ":" + pad(remainingSeconds);
}
