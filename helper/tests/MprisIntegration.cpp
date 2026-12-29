#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QTcpServer>
#include <QTcpSocket>
#include <QtTest>

class MockLmsServer final : public QObject
{
    Q_OBJECT

public:
    QString mode = QStringLiteral("play");
    int currentIndex = 0;
    QList<QJsonArray> commands;

    ~MockLmsServer() override
    {
        const QList<QTcpSocket *> sockets = m_buffers.keys();
        for (QTcpSocket *socket : sockets) {
            disconnect(socket, nullptr, this, nullptr);
            socket->abort();
        }
        m_buffers.clear();
        m_server.close();
    }

    bool listen()
    {
        connect(&m_server, &QTcpServer::newConnection, this, [this] {
            while (QTcpSocket *socket = m_server.nextPendingConnection()) {
                connect(socket, &QTcpSocket::readyRead, this, [this, socket] { readRequest(socket); });
                connect(socket, &QTcpSocket::disconnected, this, [this, socket] { m_buffers.remove(socket); });
            }
        });
        return m_server.listen(QHostAddress::LocalHost, 0);
    }

    QString url() const
    {
        return QStringLiteral("http://127.0.0.1:%1").arg(m_server.serverPort());
    }

private:
    void readRequest(QTcpSocket *socket)
    {
        QByteArray &buffer = m_buffers[socket];
        buffer.append(socket->readAll());
        while (true) {
            const qsizetype headerEnd = buffer.indexOf("\r\n\r\n");
            if (headerEnd < 0) {
                return;
            }
            const QByteArray header = buffer.left(headerEnd);
            qsizetype contentLength = 0;
            const QList<QByteArray> lines = header.split('\n');
            for (QByteArray line : lines) {
                line = line.trimmed();
                if (line.toLower().startsWith("content-length:")) {
                    contentLength = line.mid(line.indexOf(':') + 1).trimmed().toLongLong();
                }
            }
            const qsizetype bodyStart = headerEnd + 4;
            if (buffer.size() < bodyStart + contentLength) {
                return;
            }
            const QJsonObject body = QJsonDocument::fromJson(buffer.mid(bodyStart, contentLength)).object();
            buffer.remove(0, bodyStart + contentLength);
            const QJsonArray params = body.value(QStringLiteral("params")).toArray();
            const QJsonArray command = params.at(1).toArray();
            const QJsonObject result = handleCommand(command);
            const QByteArray responseBody = QJsonDocument(QJsonObject{{QStringLiteral("result"), result}}).toJson(QJsonDocument::Compact);
            const QByteArray response = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: "
                + QByteArray::number(responseBody.size()) + "\r\nConnection: keep-alive\r\n\r\n" + responseBody;
            socket->write(response);
        }
    }

    QJsonObject handleCommand(const QJsonArray &command)
    {
        const QString name = command.at(0).toString();
        if (name != QLatin1String("status")) {
            commands.append(command);
        }
        if (name == QLatin1String("pause")) {
            mode = command.at(1).toInt() == 1 ? QStringLiteral("pause") : QStringLiteral("play");
        } else if (name == QLatin1String("play")) {
            mode = QStringLiteral("play");
        } else if (name == QLatin1String("stop")) {
            mode = QStringLiteral("stop");
        } else if (name == QLatin1String("playlist") && command.at(1).toString() == QLatin1String("index")) {
            currentIndex += command.at(2).toString() == QLatin1String("+1") ? 1 : -1;
        } else if (name != QLatin1String("status")) {
            return {};
        }

        const int trackId = 100 + currentIndex;
        const QJsonObject track{
            {QStringLiteral("id"), trackId},
            {QStringLiteral("title"), QStringLiteral("Track %1").arg(currentIndex)},
            {QStringLiteral("artist"), QStringLiteral("Test Artist")},
            {QStringLiteral("album"), QStringLiteral("Test Album")},
            {QStringLiteral("duration"), 100},
            {QStringLiteral("playlist index"), currentIndex}
        };
        return {
            {QStringLiteral("mode"), mode},
            {QStringLiteral("player_connected"), 1},
            {QStringLiteral("player_name"), QStringLiteral("Mock Player")},
            {QStringLiteral("playlist_cur_index"), currentIndex},
            {QStringLiteral("playlist_tracks"), 2},
            {QStringLiteral("playlist_timestamp"), 1000 + currentIndex},
            {QStringLiteral("time"), 12.5},
            {QStringLiteral("playlist_loop"), QJsonArray{track}}
        };
    }

    QTcpServer m_server;
    QHash<QTcpSocket *, QByteArray> m_buffers;
};

class MprisIntegrationTest final : public QObject
{
    Q_OBJECT

private slots:
    void initTestCase()
    {
        QVERIFY(m_server.listen());
        const QString helper = qEnvironmentVariable("LYRIONCONTROL_MPRIS_HELPER");
        QVERIFY(!helper.isEmpty());
        m_helper.start(helper, {QStringLiteral("--server"), m_server.url(),
                                QStringLiteral("--player"), QStringLiteral("02:00:00:00:00:01"),
                                QStringLiteral("--interval"), QStringLiteral("100"),
                                QStringLiteral("--timeout"), QStringLiteral("1000")});
        QVERIFY(m_helper.waitForStarted());
        QTRY_VERIFY_WITH_TIMEOUT(
            QDBusConnection::sessionBus().interface()->isServiceRegistered(
                QStringLiteral("org.mpris.MediaPlayer2.lyrioncontrol")), 10000);
    }

    void test_mprisCommandsAndMetadata()
    {
        QDBusConnection bus = QDBusConnection::sessionBus();
        QDBusInterface root(QStringLiteral("org.mpris.MediaPlayer2.lyrioncontrol"),
                            QStringLiteral("/org/mpris/MediaPlayer2"),
                            QStringLiteral("org.mpris.MediaPlayer2"), bus);
        QDBusInterface player(QStringLiteral("org.mpris.MediaPlayer2.lyrioncontrol"),
                              QStringLiteral("/org/mpris/MediaPlayer2"),
                              QStringLiteral("org.mpris.MediaPlayer2.Player"), bus);
        QVERIFY(root.isValid());
        QVERIFY(player.isValid());
        QCOMPARE(root.property("Identity").toString(), QStringLiteral("Lyrion Control"));
        QTRY_COMPARE_WITH_TIMEOUT(player.property("PlaybackStatus").toString(), QStringLiteral("Playing"), 5000);
        QTRY_COMPARE_WITH_TIMEOUT(player.property("Metadata").toMap().value(QStringLiteral("xesam:title")).toString(),
                                  QStringLiteral("Track 0"), 5000);

        player.asyncCall(QStringLiteral("PlayPause"));
        QTRY_VERIFY_WITH_TIMEOUT(m_server.commands.size() >= 1, 5000);
        QCOMPARE(m_server.commands.at(0).at(0).toString(), QStringLiteral("pause"));
        QCOMPARE(m_server.commands.at(0).at(1).toInt(), 1);
        QTRY_COMPARE_WITH_TIMEOUT(player.property("PlaybackStatus").toString(), QStringLiteral("Paused"), 5000);

        player.asyncCall(QStringLiteral("Next"));
        QTRY_VERIFY_WITH_TIMEOUT(m_server.commands.size() >= 2, 5000);
        QCOMPARE(m_server.commands.at(1).at(2).toString(), QStringLiteral("+1"));
        QTRY_COMPARE_WITH_TIMEOUT(player.property("Metadata").toMap().value(QStringLiteral("xesam:title")).toString(),
                                  QStringLiteral("Track 1"), 5000);

        player.asyncCall(QStringLiteral("Previous"));
        QTRY_VERIFY_WITH_TIMEOUT(m_server.commands.size() >= 3, 5000);
        QCOMPARE(m_server.commands.at(2).at(2).toString(), QStringLiteral("-1"));
        QTRY_COMPARE_WITH_TIMEOUT(player.property("Metadata").toMap().value(QStringLiteral("xesam:title")).toString(),
                                  QStringLiteral("Track 0"), 5000);

        player.asyncCall(QStringLiteral("Stop"));
        QTRY_VERIFY_WITH_TIMEOUT(m_server.commands.size() >= 4, 5000);
        QTRY_COMPARE_WITH_TIMEOUT(player.property("PlaybackStatus").toString(), QStringLiteral("Stopped"), 5000);

        player.asyncCall(QStringLiteral("Play"));
        QTRY_VERIFY_WITH_TIMEOUT(m_server.commands.size() >= 5, 5000);
        QTRY_COMPARE_WITH_TIMEOUT(player.property("PlaybackStatus").toString(), QStringLiteral("Playing"), 5000);

        player.asyncCall(QStringLiteral("Pause"));
        player.asyncCall(QStringLiteral("Pause"));
        QTRY_VERIFY_WITH_TIMEOUT(m_server.commands.size() >= 6, 5000);
        QTest::qWait(250);
        QCOMPARE(m_server.commands.size(), 6);
        QTRY_COMPARE_WITH_TIMEOUT(player.property("PlaybackStatus").toString(), QStringLiteral("Paused"), 5000);
    }

    void cleanupTestCase()
    {
        m_helper.terminate();
        if (!m_helper.waitForFinished(3000)) {
            m_helper.kill();
            m_helper.waitForFinished();
        }
    }

private:
    MockLmsServer m_server;
    QProcess m_helper;
};

QTEST_GUILESS_MAIN(MprisIntegrationTest)
#include "MprisIntegration.moc"
