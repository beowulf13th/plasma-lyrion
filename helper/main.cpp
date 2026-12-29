#include "MprisService.h"

#include <QCoreApplication>
#include <QCommandLineParser>

#ifdef __linux__
#include <signal.h>
#include <sys/prctl.h>
#include <unistd.h>
#endif

int main(int argc, char **argv)
{
#ifdef __linux__
    prctl(PR_SET_PDEATHSIG, SIGTERM);
    if (getppid() == 1) {
        return 1;
    }
#endif

    QCoreApplication application(argc, argv);
    QCoreApplication::setApplicationName(QStringLiteral("lyrioncontrol-mpris"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("MPRIS bridge for Lyrion Control"));
    parser.addHelpOption();
    const QCommandLineOption serverOption(QStringLiteral("server"), QStringLiteral("Lyrion base URL"), QStringLiteral("url"));
    const QCommandLineOption playerOption(QStringLiteral("player"), QStringLiteral("Lyrion player ID"), QStringLiteral("id"));
    const QCommandLineOption intervalOption(QStringLiteral("interval"), QStringLiteral("Polling interval in milliseconds"), QStringLiteral("ms"), QStringLiteral("2000"));
    const QCommandLineOption timeoutOption(QStringLiteral("timeout"), QStringLiteral("Request timeout in milliseconds"), QStringLiteral("ms"), QStringLiteral("5000"));
    parser.addOptions({serverOption, playerOption, intervalOption, timeoutOption});
    parser.process(application);

    if (!parser.isSet(serverOption) || !parser.isSet(playerOption)) {
        parser.showHelp(1);
    }

    MprisService service(parser.value(serverOption), parser.value(playerOption),
                         parser.value(intervalOption).toInt(), parser.value(timeoutOption).toInt());
    if (!service.initialize()) {
        return 2;
    }
    return QCoreApplication::exec();
}
