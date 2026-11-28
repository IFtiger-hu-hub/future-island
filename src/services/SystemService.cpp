#include "SystemService.h"

#include <QDir>
#include <QFile>
#include <cmath>
#include <sys/statvfs.h>

namespace {
QByteArray readSmallFile(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) {
        return {};
    }
    return f.readAll().trimmed();
}
} // namespace

SystemService::SystemService(QObject *parent)
    : QObject(parent)
{
    detectHardwarePaths();

    m_timer.setInterval(1500);
    connect(&m_timer, &QTimer::timeout, this, &SystemService::sampleAll);

    m_quickDeltaTimer.setSingleShot(true);
    m_quickDeltaTimer.setInterval(140);
    connect(&m_quickDeltaTimer, &QTimer::timeout, this, &SystemService::sampleAll);

    // Take one initial reading so baselines and static values are ready without ongoing polling
    sampleAll();
}

void SystemService::detectHardwarePaths()
{
    // Find Intel i915 iGPU only — never touch discrete NVIDIA GPU
    const QDir drmDir(QStringLiteral("/sys/class/drm"));
    const QStringList cards = drmDir.entryList({QStringLiteral("card[0-9]")}, QDir::Dirs, QDir::Name);
    for (const QString &card : cards) {
        const QString cardPath = drmDir.filePath(card);
        const QByteArray uevent = readSmallFile(cardPath + QStringLiteral("/device/uevent"));
        if (uevent.contains("DRIVER=i915") || uevent.contains("DRIVER=xe") || uevent.contains("DRIVER=amdgpu")) {
            m_igpuCardPath = cardPath;
            break;
        }
    }

    // Find first battery
    const QDir psuDir(QStringLiteral("/sys/class/power_supply"));
    const QStringList bats = psuDir.entryList({QStringLiteral("BAT*")}, QDir::Dirs, QDir::Name);
    if (!bats.isEmpty()) {
        m_batteryPath = psuDir.filePath(bats.first());
        m_hasBattery = true;
    }

    // Find first wireless interface
    const QDir netDir(QStringLiteral("/sys/class/net"));
    const QStringList ifaces = netDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    for (const QString &iface : ifaces) {
        if (QDir(netDir.filePath(iface) + QStringLiteral("/wireless")).exists()) {
            m_wifiIface = iface;
            break;
        }
    }
}

void SystemService::setActive(bool active)
{
    if (m_active == active) {
        return;
    }
    m_active = active;
    if (m_active) {
        // Reset baselines if returning from long idle so next delta is fresh
        m_hasCpuBaseline = false;
        m_hasGpuBaseline = false;
        sampleAll();
        m_quickDeltaTimer.start();
        m_timer.start();
    } else {
        m_timer.stop();
        m_quickDeltaTimer.stop();
    }
    Q_EMIT activeChanged();
}

void SystemService::sampleAll()
{
    sampleCpu();
    sampleGpu();
    sampleMemory();
    sampleDisk();
    sampleBattery();
    sampleWifi();
    Q_EMIT metricsChanged();
}

void SystemService::sampleCpu()
{
    const QByteArray data = readSmallFile(QStringLiteral("/proc/stat"));
    const int nl = data.indexOf('\n');
    const QByteArray line = (nl > 0) ? data.left(nl) : data;
    const QList<QByteArray> parts = line.simplified().split(' ');
    if (parts.size() < 5 || parts.first() != "cpu") {
        return;
    }

    qulonglong total = 0;
    qulonglong idle = 0;
    for (int i = 1; i < parts.size(); ++i) {
        bool ok = false;
        const qulonglong v = parts.at(i).toULongLong(&ok);
        if (ok) {
            total += v;
            if (i == 4 || i == 5) { // idle + iowait
                idle += v;
            }
        }
    }

    if (m_hasCpuBaseline && total > m_prevCpuTotal) {
        const qulonglong dTotal = total - m_prevCpuTotal;
        const qulonglong dIdle = (idle >= m_prevCpuIdle) ? (idle - m_prevCpuIdle) : 0;
        const double pct = (static_cast<double>(dTotal - dIdle) / static_cast<double>(dTotal)) * 100.0;
        m_cpuPercent = qBound(0.0, std::round(pct), 100.0);
    }
    m_prevCpuTotal = total;
    m_prevCpuIdle = idle;
    m_hasCpuBaseline = true;
}

void SystemService::sampleGpu()
{
    if (m_igpuCardPath.isEmpty()) {
        m_gpuPercent = 0.0;
        return;
    }

    const QByteArray rc6Raw = readSmallFile(m_igpuCardPath + QStringLiteral("/gt/gt0/rc6_residency_ms"));
    bool ok = false;
    const qulonglong rc6Ms = rc6Raw.toULongLong(&ok);
    if (ok) {
        if (m_hasGpuBaseline) {
            const qint64 dWall = m_gpuWallTimer.restart();
            if (dWall > 20) {
                const qulonglong dRc6 = (rc6Ms >= m_prevRc6Ms) ? (rc6Ms - m_prevRc6Ms) : 0;
                const double busy = (1.0 - qBound(0.0, static_cast<double>(dRc6) / static_cast<double>(dWall), 1.0)) * 100.0;
                m_gpuPercent = qBound(0.0, std::round(busy), 100.0);
            }
        } else {
            m_gpuWallTimer.start();
            m_hasGpuBaseline = true;
        }
        m_prevRc6Ms = rc6Ms;
        return;
    }

    // Fallback to i915 frequency ratio if rc6 counter isn't readable
    bool okAct = false;
    bool okMax = false;
    const double act = readSmallFile(m_igpuCardPath + QStringLiteral("/gt/gt0/rps_act_freq_mhz")).toDouble(&okAct);
    const double maxF = readSmallFile(m_igpuCardPath + QStringLiteral("/gt/gt0/rps_max_freq_mhz")).toDouble(&okMax);
    if (okAct && okMax && maxF > 0.0) {
        m_gpuPercent = qBound(0.0, std::round((act / maxF) * 100.0), 100.0);
    }
}

void SystemService::sampleMemory()
{
    QFile f(QStringLiteral("/proc/meminfo"));
    if (!f.open(QIODevice::ReadOnly)) {
        return;
    }

    qulonglong memTotalKb = 0;
    qulonglong memAvailKb = 0;
    while (!f.atEnd()) {
        const QByteArray line = f.readLine();
        if (line.startsWith("MemTotal:")) {
            const QList<QByteArray> parts = line.simplified().split(' ');
            if (parts.size() >= 2) {
                memTotalKb = parts.at(1).toULongLong();
            }
        } else if (line.startsWith("MemAvailable:")) {
            const QList<QByteArray> parts = line.simplified().split(' ');
            if (parts.size() >= 2) {
                memAvailKb = parts.at(1).toULongLong();
            }
        }
        if (memTotalKb > 0 && memAvailKb > 0) {
            break;
        }
    }

    if (memTotalKb > 0) {
        const qulonglong usedKb = (memTotalKb >= memAvailKb) ? (memTotalKb - memAvailKb) : 0;
        constexpr double kbPerGb = 1024.0 * 1024.0;
        m_memTotalGb = std::round((static_cast<double>(memTotalKb) / kbPerGb) * 10.0) / 10.0;
        m_memUsedGb = std::round((static_cast<double>(usedKb) / kbPerGb) * 10.0) / 10.0;
        m_memPercent = qBound(0.0, std::round((static_cast<double>(usedKb) / static_cast<double>(memTotalKb)) * 100.0), 100.0);
    }
}

void SystemService::sampleDisk()
{
    struct statvfs st {};
    if (statvfs("/", &st) != 0 || st.f_blocks == 0) {
        return;
    }
    const double totalBytes = static_cast<double>(st.f_blocks) * static_cast<double>(st.f_frsize);
    const double availBytes = static_cast<double>(st.f_bavail) * static_cast<double>(st.f_frsize);
    const double freeBytes = static_cast<double>(st.f_bfree) * static_cast<double>(st.f_frsize);
    const double usedBytes = totalBytes - freeBytes;
    const double userVisibleTotal = usedBytes + availBytes;
    constexpr double bytesPerGb = 1024.0 * 1024.0 * 1024.0;

    m_diskTotalGb = std::round((totalBytes / bytesPerGb) * 10.0) / 10.0;
    m_diskUsedGb = std::round((usedBytes / bytesPerGb) * 10.0) / 10.0;
    if (userVisibleTotal > 0.0) {
        m_diskPercent = qBound(0.0, std::round((usedBytes / userVisibleTotal) * 100.0), 100.0);
    }
}

void SystemService::sampleBattery()
{
    if (!m_hasBattery) {
        return;
    }
    bool ok = false;
    const int cap = readSmallFile(m_batteryPath + QStringLiteral("/capacity")).toInt(&ok);
    if (ok) {
        m_batteryPercent = qBound(0, cap, 100);
    }
    const QByteArray status = readSmallFile(m_batteryPath + QStringLiteral("/status"));
    m_batteryCharging = (status == "Charging");
}

void SystemService::sampleWifi()
{
    if (m_wifiIface.isEmpty()) {
        m_wifiConnected = false;
        m_wifiName = QStringLiteral("无无线网卡");
        return;
    }
    const QByteArray state = readSmallFile(QStringLiteral("/sys/class/net/") + m_wifiIface + QStringLiteral("/operstate"));
    m_wifiConnected = (state == "up");
    m_wifiName = m_wifiConnected ? m_wifiIface : QStringLiteral("未连接");
}
