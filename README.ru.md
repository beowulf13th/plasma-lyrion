# Lyrion Control

[English](README.md) | **Русский**

Виджет KDE Plasma 6 для управления воспроизведением на плеерах, подключённых к Lyrion Music Server (LMS) 9.x. Виджет отправляет команды выбранному плееру и не проигрывает звук на компьютере.

## Возможности

- подключение к LMS по HTTP или HTTPS;
- выбор управляемого плеера;
- предыдущая композиция, воспроизведение/пауза, следующая композиция;
- управление с медиаклавиш KDE через нативный MPRIS-помощник;
- отображение текущей композиции и состояния плеера;
- полная текущая очередь с выделением текущего трека;
- просмотр сохранённых плейлистов и запуск с заменой текущей очереди;
- просмотр и запуск именованных произвольных миксов Material Skin;
- автоматическое обновление только пока полное представление открыто.

## Зависимости

- KDE Plasma 6.0 или новее;
- Qt 6;
- Kirigami и Plasma Components;
- `kpackagetool6`;
- Lyrion Music Server 9.x с доступным HTTP API, обычно на порту `9000`.

Для отображения именованных произвольных миксов на сервере должен быть установлен **Material Skin**. Без него остальные функции виджета работают в обычном режиме.

Для разработки дополнительно используются Node.js 20+ (только JS-тесты), Qt QML Test Runner и `qmllint`. Для визуального запуска вне Plasma установите `plasma-sdk`. Для сборки MPRIS-помощника нужны CMake, компилятор C++17 и заголовочные файлы Qt 6 Core, Network, DBus и Test.

## Установка

### Нативный MPRIS-помощник

Соберите и установите помощника в профиль пользователя без root:

```bash
cmake -S helper -B helper/build -DCMAKE_BUILD_TYPE=Release
cmake --build helper/build
cmake --install helper/build --prefix "$HOME/.local"
```

Исполняемый файл `lyrioncontrol-mpris` должен быть доступен в `PATH`; `$HOME/.local/bin` обычно уже включён в него. Виджет автоматически запускает и останавливает помощника при включённой MPRIS-интеграции.

### Пакет виджета

Из корня проекта, без root:

```bash
kpackagetool6 -t Plasma/Applet -i package
```

После установки добавьте **Lyrion Control** через стандартный диалог виджетов Plasma.

Обновление уже установленной версии:

```bash
kpackagetool6 -t Plasma/Applet -u package
```

Удаление:

```bash
kpackagetool6 -t Plasma/Applet -r ru.maksimvoloshin.lyrioncontrol
```

После обновления может потребоваться повторно добавить виджет или перезапустить Plasma, если старая версия уже загружена в текущем сеансе.

## Настройка

1. Откройте настройки виджета.
2. Укажите адрес сервера, например `http://192.168.1.20:9000`.
3. При необходимости измените интервал опроса (`1000–10000 мс`) и тайм-аут запроса (`2000–15000 мс`).
4. Оставьте включённым пункт **«Управление с медиаклавиш KDE (MPRIS)»** для аппаратных медиаклавиш.
5. Сохраните настройки и выберите плеер в верхнем выпадающем списке.

Если схема адреса не указана, используется `http://`. При пустом адресе сетевые запросы не выполняются. Если на сервере ровно один подключённый плеер, он выбирается автоматически.

Кнопка запуска сохранённого плейлиста или произвольного микса заменяет текущую очередь выбранного плеера и начинает воспроизведение. Именованные миксы загружаются через Material Skin вместе с плейлистами при открытии вкладки. Сам виджет музыку автоматически не запускает.

Пока MPRIS включён, помощник продолжает опрашивать выбранный плеер даже при закрытом всплывающем окне, чтобы медиаклавиши KDE оставались доступными. Помощник управляет только воспроизведением; громкость и перемотка не поддерживаются.

## Запуск в plasmoidviewer

При установленном `plasma-sdk`:

```bash
plasmoidviewer -a ru.maksimvoloshin.lyrioncontrol
```

## Проверки

Чистые JS-тесты с сохранёнными JSON-фикстурами:

```bash
node --test tests/*.test.js
```

QML-тесты контроллера и компонентов:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qmltestrunner -input tests/qml
```

На системах, где Qt 6 находится в `PATH`, достаточно команды `qmltestrunner`.

Статическая проверка QML:

```bash
/usr/lib64/qt6/bin/qmllint -I package/contents/ui package/contents/ui/*.qml package/contents/config/config.qml
```

Интеграционный тест нативного MPRIS-помощника с имитационным LMS и отдельной D-Bus-сессией:

```bash
cmake -S helper -B helper/build -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build helper/build
ctest --test-dir helper/build --output-on-failure
```

Read-only проверка реального сервера (загружает плееров, статус, очередь и плейлисты, но не отправляет команд управления):

```bash
QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qml tests/live/LiveHarness.qml 'http://192.168.1.20:9000'
```

Полная проверка команд на реальном плеере:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qml tests/live/ControlHarness.qml 'http://192.168.1.20:9000'
```

Этот сценарий переключает воспроизведение и треки, несколько раз запускает первый сохранённый плейлист и **заменяет текущую очередь**. Запускайте его только на плеере, состоянием которого можно управлять.

Проверка именованного микса Material Skin также заменяет очередь:

```bash
QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qml tests/live/RandomMixHarness.qml 'http://192.168.1.20:9000' '2TALL'
```

## Структура

- `package/contents/code/` — JSON-RPC-клиент, нормализация моделей и форматирование;
- `package/contents/ui/LmsController.qml` — состояние, опрос, постраничная загрузка и команды;
- `package/contents/ui/` — компактное и полное представления, страницы и делегаты;
- `package/contents/config/` — сохраняемая конфигурация Plasma;
- `helper/` — нативный C++ MPRIS-помощник и его D-Bus integration-тест;
- `tests/` — JS/QML-тесты и read-only интеграционная проверка;
- `po/ru.po` — исходник русского перевода.

## Лицензия

GNU General Public License v3.0. Полный текст находится в `LICENSE`.

---

## Купить мне токенов для ИИ

- <img src="docs/icons/ton.svg" alt="TON" width="20" height="20"> **USDT — TON:** `UQBNs8EtdnmAgjl6hSu3qZUkRnF3Fml0i9T34KlcI3mmUCkm`
- <img src="docs/icons/tron.svg" alt="TRON" width="20" height="20"> **USDT — TRON (TRC20):** `TGyWHfPoPCdc4Zb51d48QSxTJLSLAx2h2w`
- <img src="docs/icons/ethereum.svg" alt="Ethereum" width="20" height="20"> **Ethereum (ETH):** `0x7fbEB820937C763334Ca38eFF3bd40D22f7Fe433`
- <img src="docs/icons/solana.svg" alt="Solana" width="20" height="20"> **Solana (SOL):** `Ei9qkoNTt8V5W72aYGLhSUXTs3PxPecBWsxXZZm5MaR5`
