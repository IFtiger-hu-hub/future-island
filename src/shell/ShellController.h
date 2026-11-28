#pragma once

#include "BlurHelper.h"

#include <QElapsedTimer>
#include <QObject>
#include <QRectF>
#include <QRegion>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class QQmlEngine;
class QQuickWindow;
class QScreen;
class StoreService;

class ShellController : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool expanded READ expanded WRITE setExpanded NOTIFY expandedChanged)
    Q_PROPERTY(QString activePage READ activePage WRITE setActivePage NOTIFY activePageChanged)
    Q_PROPERTY(QString activePopover READ activePopover WRITE setActivePopover NOTIFY activePopoverChanged)
    Q_PROPERTY(QString screenName READ screenName NOTIFY screenNameChanged)
    Q_PROPERTY(QStringList availableScreens READ availableScreens NOTIFY availableScreensChanged)
    Q_PROPERTY(int screenWidth READ screenWidth NOTIFY screenGeometryChanged)
    Q_PROPERTY(int screenHeight READ screenHeight NOTIFY screenGeometryChanged)
    Q_PROPERTY(double uiScale READ uiScale WRITE setUiScale NOTIFY uiScaleChanged)
    Q_PROPERTY(QString widthMode READ widthMode WRITE setWidthMode NOTIFY widthModeChanged)
    Q_PROPERTY(int customWidth READ customWidth WRITE setCustomWidth NOTIFY customWidthChanged)
    Q_PROPERTY(double glassOpacity READ glassOpacity WRITE setGlassOpacity NOTIFY glassOpacityChanged)
    Q_PROPERTY(int dwellMs READ dwellMs WRITE setDwellMs NOTIFY dwellMsChanged)
    Q_PROPERTY(int collapseDelayMs READ collapseDelayMs WRITE setCollapseDelayMs NOTIFY collapseDelayMsChanged)
    Q_PROPERTY(bool autoHide READ autoHide WRITE setAutoHide NOTIFY autoHideChanged)
    Q_PROPERTY(bool blurEnabled READ blurEnabled WRITE setBlurEnabled NOTIFY blurEnabledChanged)
    Q_PROPERTY(bool blurAvailable READ blurAvailable CONSTANT)
    Q_PROPERTY(bool toastVisible READ toastVisible NOTIFY toastChanged)
    Q_PROPERTY(QVariantMap toastData READ toastData NOTIFY toastChanged)
    Q_PROPERTY(bool keyboardFocusNeeded READ keyboardFocusNeeded NOTIFY keyboardFocusNeededChanged)
    Q_PROPERTY(double rssMb READ rssMb NOTIFY rssMbChanged)
    Q_PROPERTY(double pssMb READ pssMb NOTIFY rssMbChanged)
    Q_PROPERTY(double privateMb READ privateMb NOTIFY rssMbChanged)

public:
    explicit ShellController(StoreService *store, QObject *parent = nullptr);

    void attachWindow(QQuickWindow *window, QQmlEngine *engine);
    QScreen *preferredInitialScreen() const;

    bool expanded() const { return m_expanded; }
    void setExpanded(bool expanded);

    QString activePage() const { return m_activePage; }
    void setActivePage(const QString &page);

    QString activePopover() const { return m_activePopover; }
    void setActivePopover(const QString &popover);

    QString screenName() const { return m_screenName; }
    QStringList availableScreens() const;
    int screenWidth() const { return m_screenWidth; }
    int screenHeight() const { return m_screenHeight; }

    double uiScale() const { return m_uiScale; }
    void setUiScale(double scale);

    QString widthMode() const { return m_widthMode; }
    void setWidthMode(const QString &mode);

    int customWidth() const { return m_customWidth; }
    void setCustomWidth(int width);

    double glassOpacity() const { return m_glassOpacity; }
    void setGlassOpacity(double opacity);

    int dwellMs() const { return m_dwellMs; }
    void setDwellMs(int ms);

    int collapseDelayMs() const { return m_collapseDelayMs; }
    void setCollapseDelayMs(int ms);

    bool autoHide() const { return m_autoHide; }
    void setAutoHide(bool autoHide);

    bool blurEnabled() const { return m_blurEnabled; }
    void setBlurEnabled(bool enabled);

    bool blurAvailable() const { return m_blurHelper.isAvailable(); }

    bool toastVisible() const { return m_toastVisible; }
    QVariantMap toastData() const { return m_toastData; }

    double rssMb() const { return m_rssMb; }
    double pssMb() const { return m_pssMb; }
    double privateMb() const { return m_privateMb; }
    QRect inputMaskBounds() const { return m_lastInputRegion.boundingRect(); }

    Q_INVOKABLE void toggle();
    Q_INVOKABLE void show();
    Q_INVOKABLE void hide();
    Q_INVOKABLE void selectScreen(const QString &name);
    Q_INVOKABLE void setCustomWidthMode(int width);
    bool keyboardFocusNeeded() const { return m_keyboardFocusNeeded; }
    Q_INVOKABLE void setKeyboardFocusNeeded(bool needed);
    Q_INVOKABLE void updateGeometryRegions(const QRectF &hotzone,
                                             const QVariantList &interactiveRects,
                                             const QVariantList &blurSpecs,
                                             bool blurEnabled);
    Q_INVOKABLE void pushToast(const QVariantMap &payload);
    Q_INVOKABLE void dismissToast();
    Q_INVOKABLE void trimMemory();
    Q_INVOKABLE double refreshMemoryStats();

Q_SIGNALS:
    void expandedChanged();
    void activePageChanged();
    void activePopoverChanged();
    void screenNameChanged();
    void availableScreensChanged();
    void screenGeometryChanged();
    void uiScaleChanged();
    void widthModeChanged();
    void customWidthChanged();
    void glassOpacityChanged();
    void dwellMsChanged();
    void collapseDelayMsChanged();
    void autoHideChanged();
    void blurEnabledChanged();
    void toastChanged();
    void keyboardFocusNeededChanged();
    void rssMbChanged();

private:
    struct MemoryStats {
        double rssMb = 0.0;
        double pssMb = 0.0;
        double privateMb = 0.0;
    };

    void flushBlurRegion();
    void bindScreenGeometry(QScreen *screen);
    MemoryStats readProcessMemoryStats() const;

    StoreService *m_store = nullptr;
    QQuickWindow *m_window = nullptr;
    QQmlEngine *m_engine = nullptr;
    BlurHelper m_blurHelper;

    bool m_expanded = false;
    QString m_activePage = QStringLiteral("home");
    QString m_activePopover;
    QString m_screenName;
    int m_screenWidth = 1920;
    int m_screenHeight = 1080;
    QMetaObject::Connection m_screenGeomConn;
    double m_uiScale = 1.0;
    QString m_widthMode = QStringLiteral("auto");
    int m_customWidth = 1040;
    double m_glassOpacity = 0.62;
    int m_dwellMs = 70;
    int m_collapseDelayMs = 280;
    bool m_autoHide = true;
    bool m_blurEnabled = true;

    bool m_toastVisible = false;
    QVariantMap m_toastData;
    QTimer m_toastTimer;

    QTimer m_trimTimer;
    QTimer m_blurSettleTimer;
    QElapsedTimer m_blurRateTimer;

    QRegion m_lastInputRegion;
    QRegion m_lastBlurRegion;
    QRegion m_pendingBlurRegion;
    bool m_blurActive = false;
    bool m_pendingBlurEnable = false;
    int m_lastBlurSpecCount = 0;
    QList<QRect> m_lastBlurRects;
    bool m_keyboardFocusNeeded = false;
    double m_rssMb = 0.0;
    double m_pssMb = 0.0;
    double m_privateMb = 0.0;
};
