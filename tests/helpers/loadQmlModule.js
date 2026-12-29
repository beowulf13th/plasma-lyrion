const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

function loadQmlModule(relativePath, exportNames, globals = {}) {
    const filename = path.resolve(__dirname, "../..", relativePath);
    let source = fs.readFileSync(filename, "utf8");
    source = source.replace(/^\.pragma library\s*$/gm, "");
    source = source.replace(/^\.import .*$/gm, "");
    source += `\nthis.__exports = { ${exportNames.join(", ")} };`;

    const context = vm.createContext({ console, ...globals });
    vm.runInContext(source, context, { filename });
    return context.__exports;
}

function fixture(name) {
    return JSON.parse(fs.readFileSync(path.resolve(__dirname, "../fixtures", name), "utf8"));
}

module.exports = { fixture, loadQmlModule };
