#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QTimer>

class SystemService : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(double cpuPercent READ cpuPercent NOTIFY metricsChanged)
    Q_PROPERTY(double gpuPercent READ gpuPercent NOTIFY metricsChanged)
    Q_PROPERTY(QString gpuLabel READ gpuLabel CONSTANT)
    Q_PROPERTY(double memPercent READ memPercent NOTIFY metricsChanged)
    Q_PROPERTY(double memUsedGb READ memUsedGb NOTIFY metricsChanged)
    Q_PROPERTY(double memTotalGb READ memTotalGb NOTIFY metricsChanged)
    Q_PROPERTY(double diskPercent READ diskPercent NOTIFY metricsChanged)
    Q_PROPERTY(double diskUsedGb READ diskUsedGb NOTIFY metricsChanged)
    Q_PROPERTY(double diskTotalGb READ diskTotalGb NOTIFY metricsChanged)
    Q_PROPERTY(int batteryPercent READ batteryPercent NOTIFY metricsChanged)
    Q_PROPERTY(bool batteryCharging READ batteryCharging NOTIFY metricsChanged)
    Q_PROPERTY(bool hasBattery READ hasBattery CONSTANT)
    Q_PROPERTY(bool wifiConnected READ wifiConnected NOTIFY metricsChanged)
    Q_PROPERTY(QString wifiName READ wifiName NOTIFY metricsChanged)

public:
    explicit SystemService(QObject *parent = nullptr);

    bool active() const { return m_active; }
    void setActive(bool active);

    double cpuPercent() const { return m_cpuPercent; }
    double gpuPercent() const { return m_gpuPercent; }
    QString gpuLabel() const { return m_gpuLabel; }
    double memPercent() const { return m_memPercent; }
    double memUsedGb() const { return m_memUsedGb; }
    double memTotalGb() const { return m_memTotalGb; }
    double diskPercent() const { return m_diskPercent; }
    double diskUsedGb() const { return m_diskUsedGb; }
    double diskTotalGb() const { return m_diskTotalGb; }
    int batteryPercent() const { return m_batteryPercent; }
    bool batteryCharging() const { return m_batteryCharging; }
    bool hasBattery() const { return m_hasBattery; }
    bool wifiConnected() const { return m_wifiConnected; }
    QString wifiName() const { return m_wifiName; }

public Q_SLOTS:
    void sampleAll();

Q_SIGNALS:
    void activeChanged();
    void metricsChanged();

private:
    void detectHardwarePaths();
    void sampleCpu();
    void sampleGpu();
    void sampleMemory();
    void sampleDisk();
    void sampleBattery();
    void sampleWifi();

    bool m_active = false;
    QTimer m_timer;
    QTimer m_quickDeltaTimer;

    QString m_igpuCardPath;
    QString m_batteryPath;
    QString m_wifiIface;
    QString m_gpuLabel = QStringLiteral("iGPU");
    bool m_hasBattery = false;

    qulonglong m_prevCpuTotal = 0;
    qulonglong m_prevCpuIdle = 0;
    bool m_hasCpuBaseline = false;

    qulonglong m_prevRc6Ms = 0;
    bool m_hasGpuBaseline = false;
    QElapsedTimer m_gpuWallTimer;

    double m_cpuPercent = 0.0;
    double m_gpuPercent = 0.0;
    double m_memPercent = 0.0;
    double m_memUsedGb = 0.0;
    double m_memTotalGb = 0.0;
    double m_diskPercent = 0.0;
    double m_diskUsedGb = 0.0;
    double m_diskTotalGb = 0.0;
    int m_batteryPercent = 100;
    bool m_batteryCharging = false;
    bool m_wifiConnected = false;
    QString m_wifiName = QStringLiteral("Wi-Fi");
};
