#include "ThemeIconProvider.h"

#include <QFileInfo>
#include <QIcon>
#include <QPainter>
#include <QUrl>

ThemeIconProvider::ThemeIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap ThemeIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    const QString decoded = QUrl::fromPercentEncoding(id.toUtf8());
    const int targetW = (requestedSize.width() > 0) ? qMin(requestedSize.width(), 128) : 48;
    const int targetH = (requestedSize.height() > 0) ? qMin(requestedSize.height(), 128) : 48;
    const QSize targetSize(targetW, targetH);

    QIcon icon;
    if (decoded.startsWith(QLatin1Char('/')) && QFileInfo::exists(decoded)) {
        icon = QIcon(decoded);
    } else if (decoded.startsWith(QStringLiteral("file://"))) {
        const QString localPath = QUrl(decoded).toLocalFile();
        if (QFileInfo::exists(localPath)) {
            icon = QIcon(localPath);
        }
    }

    if (icon.isNull() && !decoded.isEmpty()) {
        icon = QIcon::fromTheme(decoded);
    }
    if (icon.isNull()) {
        icon = QIcon::fromTheme(QStringLiteral("application-x-executable"));
    }

    QPixmap pixmap;
    if (!icon.isNull()) {
        pixmap = icon.pixmap(targetSize);
    }

    if (pixmap.isNull()) {
        pixmap = QPixmap(targetSize);
        pixmap.fill(Qt::transparent);
        QPainter p(&pixmap);
        p.setRenderHint(QPainter::Antialiasing);
        p.setBrush(QColor(255, 255, 255, 40));
        p.setPen(Qt::NoPen);
        p.drawRoundedRect(pixmap.rect().adjusted(2, 2, -2, -2), targetW * 0.25, targetH * 0.25);
    }

    if (size) {
        *size = pixmap.size();
    }
    return pixmap;
}
