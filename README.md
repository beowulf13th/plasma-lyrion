# Lyrion Control

**English** | [Русский](README.ru.md)

A KDE Plasma 6 widget for controlling playback on players connected to Lyrion Music Server (LMS) 9.x. The widget sends commands to the selected player and does not play audio on the local computer.

## Features

- Connect to LMS over HTTP or HTTPS.
- Select the player to control.
- Previous track, play/pause, and next track controls.
- KDE media-key integration through a native MPRIS helper.
- Display the current track and player state.
- Browse the complete current queue with the current track highlighted.
- Browse saved playlists and play them by replacing the current queue.
- Browse and launch named random mixes provided by Material Skin.
- Automatically refresh only while the full representation is open.

## Requirements

- KDE Plasma 6.0 or later;
- Qt 6;
- Kirigami and Plasma Components;
- `kpackagetool6`;
- Lyrion Music Server 9.x with its HTTP API accessible, usually on port `9000`.

**Material Skin** must be installed on the server to display named random mixes. All other widget features work without it.

Development additionally uses Node.js 20+ (for JavaScript tests only), Qt QML Test Runner, and `qmllint`. Install `plasma-sdk` to run the widget visually outside Plasma. Building the MPRIS helper requires CMake, a C++17 compiler, and Qt 6 Core, Network, DBus, and Test development files.

## Installation

### Native MPRIS helper

Build and install the helper into the user profile, without root privileges:

```bash
cmake -S helper -B helper/build -DCMAKE_BUILD_TYPE=Release
cmake --build helper/build
cmake --install helper/build --prefix "$HOME/.local"
```

The resulting `lyrioncontrol-mpris` executable must be available in `PATH`; `$HOME/.local/bin` is commonly already included. The widget starts and stops the helper automatically when MPRIS integration is enabled.

### Widget package

From the project root, without root privileges:

```bash
kpackagetool6 -t Plasma/Applet -i package
```

After installation, add **Lyrion Control** through the standard Plasma widget dialog.

Upgrade an installed version:

```bash
kpackagetool6 -t Plasma/Applet -u package
```

Remove the widget package:

```bash
kpackagetool6 -t Plasma/Applet -r ru.maksimvoloshin.lyrioncontrol
```

After an upgrade, you may need to re-add the widget or restart Plasma if the previous version is already loaded in the current session.

## Configuration

1. Open the widget settings.
2. Enter the server address, for example `http://192.168.1.20:9000`.
3. Optionally adjust the polling interval (`1000–10000 ms`) and request timeout (`2000–15000 ms`).
4. Keep **Integrate with KDE media keys (MPRIS)** enabled to use hardware media keys.
5. Save the settings and select a player from the drop-down list at the top.

If the address has no scheme, `http://` is assumed. No network requests are made while the address is empty. If exactly one connected player is available, it is selected automatically.

Starting a saved playlist or random mix replaces the selected player's current queue and starts playback. Named mixes are loaded through Material Skin together with playlists when the tab is opened. The widget never starts music automatically.

While MPRIS is enabled, the helper continues polling the selected player when the popup is closed so that KDE media keys remain available. It controls transport only; volume and seeking are outside its scope.

## Running with plasmoidviewer

With `plasma-sdk` installed:

```bash
plasmoidviewer -a ru.maksimvoloshin.lyrioncontrol
```

## Checks

Pure JavaScript tests with saved JSON fixtures:

```bash
node --test tests/*.test.js
```

QML tests for the controller and components:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qmltestrunner -input tests/qml
```

On systems where Qt 6 tools are in `PATH`, `qmltestrunner` is sufficient.

Static QML analysis:

```bash
/usr/lib64/qt6/bin/qmllint -I package/contents/ui package/contents/ui/*.qml package/contents/config/config.qml
```

Native MPRIS integration test with a mock LMS and an isolated D-Bus session:

```bash
cmake -S helper -B helper/build -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build helper/build
ctest --test-dir helper/build --output-on-failure
```

Read-only verification against a real server (loads players, status, queue, playlists, and random mixes without sending playback commands):

```bash
QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qml tests/live/LiveHarness.qml 'http://192.168.1.20:9000'
```

Full playback-command verification on a real player:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qml tests/live/ControlHarness.qml 'http://192.168.1.20:9000'
```

This scenario changes playback and tracks, starts the first saved playlist several times, and **replaces the current queue**. Run it only on a player you are allowed to control.

Verification of a named Material Skin random mix also replaces the queue:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qml tests/live/RandomMixHarness.qml 'http://192.168.1.20:9000' '2TALL'
```

## Project layout

- `package/contents/code/` — JSON-RPC client, model normalization, and formatting;
- `package/contents/ui/LmsController.qml` — state, polling, pagination, and commands;
- `package/contents/ui/` — compact and full representations, pages, and delegates;
- `package/contents/config/` — persistent Plasma configuration;
- `helper/` — native C++ MPRIS helper and its D-Bus integration test;
- `tests/` — JavaScript/QML tests and live integration checks;
- `po/ru.po` — Russian translation source.

## License

GNU General Public License v3.0. See `LICENSE` for the full text.

---

## Buy me AI tokens

- <img src="docs/icons/ton.svg" alt="TON" width="20" height="20"> **USDT — TON:** `UQBNs8EtdnmAgjl6hSu3qZUkRnF3Fml0i9T34KlcI3mmUCkm`
- <img src="docs/icons/tron.svg" alt="TRON" width="20" height="20"> **USDT — TRON (TRC20):** `TGyWHfPoPCdc4Zb51d48QSxTJLSLAx2h2w`
- <img src="docs/icons/ethereum.svg" alt="Ethereum" width="20" height="20"> **Ethereum (ETH):** `0x7fbEB820937C763334Ca38eFF3bd40D22f7Fe433`
- <img src="docs/icons/solana.svg" alt="Solana" width="20" height="20"> **Solana (SOL):** `Ei9qkoNTt8V5W72aYGLhSUXTs3PxPecBWsxXZZm5MaR5`
