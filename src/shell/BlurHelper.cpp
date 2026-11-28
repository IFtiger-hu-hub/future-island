#include "BlurHelper.h"

#include <QDebug>
#include <QLibrary>
#include <QVector>
#include <QWindow>
#include <cmath>

#ifdef HAVE_KF6_WINDOWSYSTEM
#include <KWindowEffects>
#endif

BlurHelper::BlurHelper()
{
#ifdef HAVE_KF6_WINDOWSYSTEM
    m_available = true;
    qInfo() << "[BlurHelper] Using compile-time KF6::WindowSystem";
#else
    const QStringList candidates = {
        QStringLiteral("KF6WindowSystem"),
        QStringLiteral("/usr/lib64/libKF6WindowSystem.so.6"),
        QStringLiteral("libKF6WindowSystem.so.6"),
    };
    for (const QString &name : candidates) {
        auto *lib = new QLibrary(name, 6);
        if (!lib->load()) {
            delete lib;
            lib = new QLibrary(name);
            if (!lib->load()) {
                delete lib;
                continue;
            }
        }
        auto fn = reinterpret_cast<EnableBlurBehindFn>(
            lib->resolve("_ZN14KWindowEffects16enableBlurBehindEP7QWindowbRK7QRegion"));
        if (fn) {
            m_enableBlurBehind = fn;
            m_available = true;
            qInfo() << "[BlurHelper] Resolved KWindowEffects::enableBlurBehind from" << lib->fileName();
            return;
        }
        delete lib;
    }
    qWarning() << "[BlurHelper] KWindowEffects::enableBlurBehind unavailable; blur disabled";
#endif
}

bool BlurHelper::setBlurRegion(QWindow *window, bool enable, const QRegion &region)
{
    if (!window || !m_available) {
        return false;
    }
#ifdef HAVE_KF6_WINDOWSYSTEM
    KWindowEffects::enableBlurBehind(window, enable, region);
    return true;
#else
    if (!m_enableBlurBehind) {
        return false;
    }
    m_enableBlurBehind(window, enable, region);
    return true;
#endif
}

QRegion BlurHelper::roundedRectRegion(const QRect &rect, int radius)
{
    const QRect insetRect = rect.adjusted(1, 1, -1, -1);
    if (insetRect.width() <= 0 || insetRect.height() <= 0) {
        return {};
    }
    const int r = qMin(qMax(0, radius - 1), qMin(insetRect.width(), insetRect.height()) / 2);
    if (r <= 1) {
        return QRegion(insetRect);
    }

    QVector<QRect> spans;
    spans.reserve(2 * r + 1);

    auto calcInset = [r](int rowFromEdge) -> int {
        const double dy = static_cast<double>(r) - 0.5 - static_cast<double>(rowFromEdge);
        const double dx = std::sqrt(qMax(0.0, static_cast<double>(r) * r - dy * dy));
        return qMax(0, static_cast<int>(std::floor(static_cast<double>(r) - dx + 0.5)));
    };

    for (int y = 0; y < r; ++y) {
        const int inset = calcInset(y);
        const int w = insetRect.width() - 2 * inset;
        if (w > 0) {
            spans.append(QRect(insetRect.x() + inset, insetRect.y() + y, w, 1));
        }
    }

    const int midH = insetRect.height() - 2 * r;
    if (midH > 0) {
        spans.append(QRect(insetRect.x(), insetRect.y() + r, insetRect.width(), midH));
    }

    for (int y = r - 1; y >= 0; --y) {
        const int inset = calcInset(y);
        const int w = insetRect.width() - 2 * inset;
        if (w > 0) {
            spans.append(QRect(insetRect.x() + inset, insetRect.y() + insetRect.height() - 1 - y, w, 1));
        }
    }

    QRegion reg;
    reg.setRects(spans.constData(), spans.size());
    return reg;
}
