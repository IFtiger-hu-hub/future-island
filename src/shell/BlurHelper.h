#pragma once

#include <QRegion>

class QWindow;

class BlurHelper
{
public:
    BlurHelper();

    bool isAvailable() const { return m_available; }
    bool setBlurRegion(QWindow *window, bool enable, const QRegion &region);

    static QRegion roundedRectRegion(const QRect &rect, int radius);

private:
    using EnableBlurBehindFn = void (*)(QWindow *, bool, const QRegion &);

    EnableBlurBehindFn m_enableBlurBehind = nullptr;
    bool m_available = false;
};
