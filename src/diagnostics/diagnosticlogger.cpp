/*
 * Copyright (C) 2026 edp17
 * GPL-3.0-or-later
 */
#include "diagnosticlogger.h"

#include <cstdio>
#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QMutexLocker>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTextStream>
#include <QThread>
#include <QStringList>

namespace {
const qint64 MaxLogBytes = 2 * 1024 * 1024;
const int RotatedLogCount = 2;

QString stamp(const QString &format = QStringLiteral("yyyy-MM-ddTHH:mm:ss.zzz"))
{
    return QDateTime::currentDateTime().toString(format);
}
}

DiagnosticLogger *DiagnosticLogger::s_instance = nullptr;

DiagnosticLogger::DiagnosticLogger(const QString &storageDirectory,
                                   QObject *parent)
    : QObject(parent)
    , m_directory(QDir(storageDirectory).filePath(QStringLiteral("diagnostics")))
    , m_logPath(QDir(m_directory).filePath(QStringLiteral("sailvideo-diagnostics.log")))
    , m_file(m_logPath)
{
}

DiagnosticLogger::~DiagnosticLogger()
{
    QMutexLocker locker(&m_mutex);
    if (m_installed && s_instance == this) {
        qInstallMessageHandler(m_previousHandler);
        s_instance = nullptr;
    }
    if (m_file.isOpen()) {
        m_file.flush();
        m_file.close();
    }
}

QString DiagnosticLogger::logPath() const { return m_logPath; }
QString DiagnosticLogger::lastExportPath() const { return m_lastExportPath; }
QString DiagnosticLogger::lastError() const { return m_lastError; }

void DiagnosticLogger::install()
{
    QMutexLocker locker(&m_mutex);
    if (m_installed) return;

    QDir(m_directory).mkpath(QStringLiteral("."));
    s_instance = this;
    m_previousHandler = qInstallMessageHandler(&DiagnosticLogger::messageHandler);
    m_installed = true;

    if (ensureOpen()) {
        const QString header =
                QStringLiteral("\n=== SailVideo diagnostic session ===\n"
                               "started=%1\nversion=%2\n"
                               "retention=current + 2 rotations, 2 MiB each\n"
                               "====================================\n")
                .arg(stamp(), QCoreApplication::applicationVersion());
        const QByteArray bytes = header.toUtf8();
        rotateIfNeeded(bytes.size());
        if (ensureOpen()) {
            m_file.write(bytes);
            m_file.flush();
        }
    }
}

void DiagnosticLogger::setConsoleEnabled(bool enabled)
{
    QMutexLocker locker(&m_mutex);
    m_consoleEnabled = enabled;
}

void DiagnosticLogger::messageHandler(QtMsgType type,
                                      const QMessageLogContext &context,
                                      const QString &message)
{
    if (s_instance) {
        s_instance->handleMessage(type, context, message);
    }
}

void DiagnosticLogger::handleMessage(QtMsgType type,
                                     const QMessageLogContext &context,
                                     const QString &message)
{
    QMutexLocker locker(&m_mutex);

    if (shouldPersist(type, message) && ensureOpen()) {
        const QString clean = sanitize(message);
        const QString category = context.category && *context.category
                ? QString::fromUtf8(context.category)
                : QStringLiteral("default");
        const quintptr threadId =
                reinterpret_cast<quintptr>(QThread::currentThreadId());
        const QString line =
                QStringLiteral("%1 [%2] [thread=0x%3] [%4] %5\n")
                .arg(stamp(), levelName(type), QString::number(threadId, 16),
                     category, clean);
        const QByteArray bytes = line.toUtf8();
        rotateIfNeeded(bytes.size());
        if (ensureOpen()) {
            m_file.write(bytes);
        }
    }

    const bool forward = m_consoleEnabled
            || type == QtCriticalMsg || type == QtFatalMsg;
    QtMessageHandler previous = m_previousHandler;
    locker.unlock();

    if (forward) {
        if (previous) {
            previous(type, context, message);
        } else {
            const QByteArray formatted =
                    qFormatLogMessage(type, context, message).toLocal8Bit();
            std::fputs(formatted.constData(), stderr);
            std::fputc('\n', stderr);
            std::fflush(stderr);
        }
    }
}

bool DiagnosticLogger::shouldPersist(QtMsgType type,
                                     const QString &message) const
{
    if (type == QtWarningMsg || type == QtCriticalMsg || type == QtFatalMsg)
        return true;
    return message.contains(QStringLiteral("SailVideo"))
            || (message.startsWith(QLatin1Char('['))
                && message.contains(QStringLiteral("Cast")));
}

QString DiagnosticLogger::sanitize(const QString &message) const
{
    QString clean = message;
    static const QRegularExpression urlCredentials(
                QStringLiteral(R"((\b[A-Za-z][A-Za-z0-9+.-]*://)([^\s/@:]+):([^\s/@]+)@)"));
    clean.replace(urlCredentials,
                  QStringLiteral("\\1<redacted>:<redacted>@"));

    static const QRegularExpression passwordField(
                QStringLiteral(R"((?i)([\"']?(?:password|passwd|pwd)[\"']?\s*[:=]\s*)([\"'][^\"']*[\"']|[^\s,;}\]]+))"));
    clean.replace(passwordField, QStringLiteral("\\1<redacted>"));
    return clean;
}

QString DiagnosticLogger::levelName(QtMsgType type) const
{
    switch (type) {
    case QtDebugMsg: return QStringLiteral("DEBUG");
    case QtInfoMsg: return QStringLiteral("INFO");
    case QtWarningMsg: return QStringLiteral("WARN");
    case QtCriticalMsg: return QStringLiteral("CRITICAL");
    case QtFatalMsg: return QStringLiteral("FATAL");
    }
    return QStringLiteral("LOG");
}

bool DiagnosticLogger::ensureOpen()
{
    if (m_file.isOpen()) return true;
    QDir directory(m_directory);
    if (!directory.exists() && !directory.mkpath(QStringLiteral(".")))
        return false;
    m_file.setFileName(m_logPath);
    return m_file.open(QIODevice::WriteOnly | QIODevice::Append | QIODevice::Text);
}

void DiagnosticLogger::rotateIfNeeded(qint64 incomingBytes)
{
    if (!m_file.isOpen() || m_file.size() + incomingBytes <= MaxLogBytes)
        return;

    m_file.flush();
    m_file.close();
    QFile::remove(rotatedPath(RotatedLogCount));
    for (int generation = RotatedLogCount - 1; generation >= 1; --generation) {
        const QString from = rotatedPath(generation);
        if (QFile::exists(from)) QFile::rename(from, rotatedPath(generation + 1));
    }
    if (QFile::exists(m_logPath)) QFile::rename(m_logPath, rotatedPath(1));
    m_file.setFileName(m_logPath);
    m_file.open(QIODevice::WriteOnly | QIODevice::Append | QIODevice::Text);
}

QString DiagnosticLogger::rotatedPath(int generation) const
{
    return m_logPath + QLatin1Char('.') + QString::number(generation);
}

QString DiagnosticLogger::exportToDownloads()
{
    QMutexLocker locker(&m_mutex);
    if (m_file.isOpen()) m_file.flush();

    QString downloads =
            QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
    if (downloads.isEmpty()) downloads = QDir::home().filePath(QStringLiteral("Downloads"));
    QDir directory(downloads);
    if (!directory.exists() && !directory.mkpath(QStringLiteral("."))) {
        setExportState(QString(), tr("Could not create the Downloads directory."));
        return QString();
    }

    const QString outputPath = directory.filePath(
                QStringLiteral("sailvideo-diagnostics-%1.txt")
                .arg(stamp(QStringLiteral("yyyyMMdd-HHmmss"))));
    QFile output(outputPath);
    if (!output.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
        setExportState(QString(), tr("Could not create diagnostic export: %1")
                       .arg(output.errorString()));
        return QString();
    }

    QTextStream stream(&output);
    stream.setCodec("UTF-8");
    stream << "SailVideo diagnostic export\n";
    stream << "generated=" << stamp() << "\n";
    stream << "version=" << QCoreApplication::applicationVersion() << "\n\n";
    stream.flush();

    const QStringList inputs = { rotatedPath(2), rotatedPath(1), m_logPath };
    for (const QString &path : inputs) {
        QFile input(path);
        if (!input.exists() || !input.open(QIODevice::ReadOnly | QIODevice::Text))
            continue;
        output.write("\n----- ");
        output.write(QFileInfo(path).fileName().toUtf8());
        output.write(" -----\n");
        output.write(input.readAll());
        output.write("\n");
    }
    output.flush();
    output.close();

    setExportState(outputPath, QString());
    return outputPath;
}

bool DiagnosticLogger::clear()
{
    QMutexLocker locker(&m_mutex);
    if (m_file.isOpen()) {
        m_file.flush();
        m_file.close();
    }
    QFile::remove(m_logPath);
    for (int generation = 1; generation <= RotatedLogCount; ++generation)
        QFile::remove(rotatedPath(generation));

    if (!ensureOpen()) {
        setExportState(QString(), tr("Could not recreate the diagnostic log."));
        return false;
    }
    const QByteArray marker =
            QStringLiteral("=== log cleared %1 ===\n").arg(stamp()).toUtf8();
    m_file.write(marker);
    m_file.flush();
    setExportState(QString(), QString());
    return true;
}

void DiagnosticLogger::setExportState(const QString &path,
                                      const QString &error)
{
    const bool changed = m_lastExportPath != path || m_lastError != error;
    m_lastExportPath = path;
    m_lastError = error;
    if (changed) emit exportStateChanged();
}
