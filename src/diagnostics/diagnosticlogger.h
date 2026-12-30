/*
 * Copyright (C) 2026 edp17
 * GPL-3.0-or-later
 */
#ifndef DIAGNOSTICLOGGER_H
#define DIAGNOSTICLOGGER_H

#include <QFile>
#include <QMessageLogContext>
#include <QMutex>
#include <QObject>
#include <QString>

class DiagnosticLogger : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString logPath READ logPath CONSTANT)
    Q_PROPERTY(QString lastExportPath READ lastExportPath NOTIFY exportStateChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY exportStateChanged)
public:
    explicit DiagnosticLogger(const QString &storageDirectory,
                              QObject *parent = nullptr);
    ~DiagnosticLogger() override;

    QString logPath() const;
    QString lastExportPath() const;
    QString lastError() const;

    void install();
    void setConsoleEnabled(bool enabled);

    Q_INVOKABLE QString exportToDownloads();
    Q_INVOKABLE bool clear();

signals:
    void exportStateChanged();

private:
    static void messageHandler(QtMsgType type,
                               const QMessageLogContext &context,
                               const QString &message);
    void handleMessage(QtMsgType type,
                       const QMessageLogContext &context,
                       const QString &message);
    bool shouldPersist(QtMsgType type, const QString &message) const;
    QString sanitize(const QString &message) const;
    QString levelName(QtMsgType type) const;
    bool ensureOpen();
    void rotateIfNeeded(qint64 incomingBytes);
    QString rotatedPath(int generation) const;
    void setExportState(const QString &path, const QString &error);

    static DiagnosticLogger *s_instance;
    QString m_directory;
    QString m_logPath;
    QString m_lastExportPath;
    QString m_lastError;
    QFile m_file;
    QMutex m_mutex;
    QtMessageHandler m_previousHandler = nullptr;
    bool m_installed = false;
    bool m_consoleEnabled = false;
};

#endif
