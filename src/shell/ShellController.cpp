#include "ShellController.h"

#include "services/StoreService.h"

#include <LayerShellQt/Window>
#include <QFile>
#include <QGuiApplication>
#include <QPixmapCache>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QScreen>
#include <QtMath>
#include <unistd.h>

#ifdef __GLIBC__
#include <malloc.h>
#endif

ShellController::ShellController(StoreService *store, QObject *parent)
    : QObject(parent), m_store(store) {
  m_glassOpacity =
      m_store->configValue(QStringLiteral("glassOpacity"), 0.62).toDouble();
  m_dwellMs = m_store->configValue(QStringLiteral("dwellMs"), 70).toInt();
  m_collapseDelayMs =
      m_store->configValue(QStringLiteral("collapseDelayMs"), 280).toInt();
  m_autoHide = m_store->configValue(QStringLiteral("autoHide"), true).toBool();
  m_blurEnabled =
      m_store->configValue(QStringLiteral("blurEnabled"), true).toBool();
  m_screenName =
      m_store->configValue(QStringLiteral("screenName"), QString()).toString();
  m_uiScale =
      std::round(
          qBound(
              0.75,
              m_store->configValue(QStringLiteral("uiScale"), 1.0).toDouble(),
              1.35) *
          20.0) /
      20.0;

  const QString savedWidthMode =
      m_store->configValue(QStringLiteral("widthMode"), QStringLiteral("auto"))
          .toString();
  if (savedWidthMode == QLatin1String("full") ||
      savedWidthMode == QLatin1String("auto") ||
      savedWidthMode == QLatin1String("custom")) {
    m_widthMode = savedWidthMode;
  }

  if (QScreen *initial = preferredInitialScreen()) {
    if (m_screenName.isEmpty()) {
      m_screenName = initial->name();
    }
    bindScreenGeometry(initial);
  }
  const int maxW = qMax(640, m_screenWidth - 16);
  m_customWidth = qBound(
      460, m_store->configValue(QStringLiteral("customWidth"), 1040).toInt(),
      maxW);

  m_toastTimer.setSingleShot(true);
  connect(&m_toastTimer, &QTimer::timeout, this,
          &ShellController::dismissToast);

  m_trimTimer.setSingleShot(true);
  m_trimTimer.setInterval(8000);
  connect(&m_trimTimer, &QTimer::timeout, this, &ShellController::trimMemory);

  m_blurSettleTimer.setSingleShot(true);
  m_blurSettleTimer.setInterval(30);
  connect(&m_blurSettleTimer, &QTimer::timeout, this,
          &ShellController::flushBlurRegion);

  connect(qGuiApp, &QGuiApplication::screenAdded, this,
          &ShellController::availableScreensChanged);
  connect(qGuiApp, &QGuiApplication::screenRemoved, this,
          &ShellController::availableScreensChanged);

  m_blurRateTimer.start();
  refreshMemoryStats();
}

void ShellController::attachWindow(QQuickWindow *window, QQmlEngine *engine) {
  m_window = window;
  m_engine = engine;
  if (m_window && m_window->screen()) {
    m_screenName = m_window->screen()->name();
    bindScreenGeometry(m_window->screen());
    Q_EMIT screenNameChanged();
  }
  if (!m_expanded) {
    // Reclaim transient cold-start parse/compile heap pages shortly after
    // startup
    m_trimTimer.start(3000);
  }
}

void ShellController::bindScreenGeometry(QScreen *screen) {
  if (m_screenGeomConn) {
    QObject::disconnect(m_screenGeomConn);
    m_screenGeomConn = {};
  }
  if (!screen) {
    return;
  }
  auto applyGeom = [this](const QRect &g) {
    const int w = qMax(640, g.width());
    const int h = qMax(480, g.height());
    if (m_screenWidth != w || m_screenHeight != h) {
      m_screenWidth = w;
      m_screenHeight = h;
      Q_EMIT screenGeometryChanged();
    }
  };
  applyGeom(screen->geometry());
  m_screenGeomConn =
      connect(screen, &QScreen::geometryChanged, this, applyGeom);
}

QScreen *ShellController::preferredInitialScreen() const {
  const auto screens = QGuiApplication::screens();
  const QString saved =
      m_store->configValue(QStringLiteral("screenName"), QString()).toString();
  if (!saved.isEmpty()) {
    for (QScreen *s : screens) {
      if (s->name() == saved) {
        return s;
      }
    }
  }
  if (QScreen *primary = QGuiApplication::primaryScreen()) {
    return primary;
  }
  return screens.isEmpty() ? nullptr : screens.first();
}

QStringList ShellController::availableScreens() const {
  QStringList names;
  const auto screens = QGuiApplication::screens();
  names.reserve(screens.size());
  for (QScreen *s : screens) {
    names.append(s->name());
  }
  return names;
}

void ShellController::setExpanded(bool expanded) {
  if (m_expanded == expanded) {
    return;
  }
  m_expanded = expanded;
  if (m_expanded) {
    m_trimTimer.stop();
    if (m_toastVisible) {
      dismissToast();
    }
  } else {
    setActivePopover(QString());
    setKeyboardFocusNeeded(false);
    m_trimTimer.start(8000);
  }
  Q_EMIT expandedChanged();
}

void ShellController::setActivePage(const QString &page) {
  const QString target =
      page.trimmed().isEmpty() ? QStringLiteral("home") : page.trimmed();
  if (m_activePage == target) {
    return;
  }
  m_activePage = target;
  Q_EMIT activePageChanged();
}

void ShellController::setActivePopover(const QString &popover) {
  if (m_activePopover == popover) {
    return;
  }
  m_activePopover = popover;
  Q_EMIT activePopoverChanged();
}

void ShellController::setUiScale(double scale) {
  const double snapped = std::round(qBound(0.75, scale, 1.35) * 20.0) / 20.0;
  if (qFuzzyCompare(m_uiScale, snapped)) {
    return;
  }
  m_uiScale = snapped;
  m_store->setConfigValue(QStringLiteral("uiScale"), snapped);
  Q_EMIT uiScaleChanged();
}

void ShellController::setWidthMode(const QString &mode) {
  const QString m = mode.trimmed().toLower();
  if (m != QLatin1String("full") && m != QLatin1String("auto") &&
      m != QLatin1String("custom")) {
    return;
  }
  if (m_widthMode == m) {
    return;
  }
  m_widthMode = m;
  m_store->setConfigValue(QStringLiteral("widthMode"), m);
  Q_EMIT widthModeChanged();
}

void ShellController::setCustomWidth(int width) {
  const int maxW = qMax(640, m_screenWidth - 16);
  const int clamped = qBound(460, width, maxW);
  if (m_customWidth == clamped) {
    return;
  }
  m_customWidth = clamped;
  m_store->setConfigValue(QStringLiteral("customWidth"), clamped);
  Q_EMIT customWidthChanged();
}

void ShellController::setCustomWidthMode(int width) {
  setCustomWidth(width);
  setWidthMode(QStringLiteral("custom"));
}

void ShellController::setGlassOpacity(double opacity) {
  const double clamped = qBound(0.25, opacity, 0.92);
  if (qFuzzyCompare(m_glassOpacity, clamped)) {
    return;
  }
  m_glassOpacity = clamped;
  m_store->setConfigValue(QStringLiteral("glassOpacity"), clamped);
  Q_EMIT glassOpacityChanged();
}

void ShellController::setDwellMs(int ms) {
  const int clamped = qBound(0, ms, 400);
  if (m_dwellMs == clamped) {
    return;
  }
  m_dwellMs = clamped;
  m_store->setConfigValue(QStringLiteral("dwellMs"), clamped);
  Q_EMIT dwellMsChanged();
}

void ShellController::setCollapseDelayMs(int ms) {
  const int clamped = qBound(80, ms, 1500);
  if (m_collapseDelayMs == clamped) {
    return;
  }
  m_collapseDelayMs = clamped;
  m_store->setConfigValue(QStringLiteral("collapseDelayMs"), clamped);
  Q_EMIT collapseDelayMsChanged();
}

void ShellController::setAutoHide(bool autoHide) {
  if (m_autoHide == autoHide) {
    return;
  }
  m_autoHide = autoHide;
  m_store->setConfigValue(QStringLiteral("autoHide"), autoHide);
  Q_EMIT autoHideChanged();
}

void ShellController::setBlurEnabled(bool enabled) {
  if (m_blurEnabled == enabled) {
    return;
  }
  m_blurEnabled = enabled;
  m_store->setConfigValue(QStringLiteral("blurEnabled"), enabled);
  Q_EMIT blurEnabledChanged();
  if (!m_blurEnabled && m_window) {
    m_blurSettleTimer.stop();
    m_blurHelper.setBlurRegion(m_window, false, QRegion());
    m_blurActive = false;
    m_lastBlurRegion = QRegion();
  }
}

void ShellController::toggle() { setExpanded(!m_expanded); }

void ShellController::show() { setExpanded(true); }

void ShellController::hide() { setExpanded(false); }

void ShellController::selectScreen(const QString &name) {
  QScreen *target = nullptr;
  for (QScreen *s : QGuiApplication::screens()) {
    if (s->name() == name) {
      target = s;
      break;
    }
  }
  if (!target || !m_window) {
    return;
  }

  const bool wasVisible = m_window->isVisible();
  const bool screenChanged = (m_window->screen() != target);

  if (wasVisible && screenChanged) {
    m_blurSettleTimer.stop();
    m_window->hide();
    m_lastInputRegion = QRegion();
    m_lastBlurRegion = QRegion();
    m_blurActive = false;
  }

  if (auto *ls = LayerShellQt::Window::get(m_window)) {
    ls->setScreen(target);
  }
  m_window->setScreen(target);
  bindScreenGeometry(target);

  if (wasVisible && screenChanged) {
    m_window->show();
  }

  if (m_screenName != name) {
    m_screenName = name;
    m_store->setConfigValue(QStringLiteral("screenName"), name);
    Q_EMIT screenNameChanged();
  }
}

void ShellController::setKeyboardFocusNeeded(bool needed) {
  if (m_keyboardFocusNeeded == needed) {
    return;
  }
  m_keyboardFocusNeeded = needed;
  if (m_window) {
    if (auto *ls = LayerShellQt::Window::get(m_window)) {
      ls->setKeyboardInteractivity(
          needed ? LayerShellQt::Window::KeyboardInteractivityOnDemand
                 : LayerShellQt::Window::KeyboardInteractivityNone);
    }
    if (needed) {
      m_window->requestActivate();
    }
  }
  Q_EMIT keyboardFocusNeededChanged();
}

void ShellController::updateGeometryRegions(
    const QRectF &hotzone, const QVariantList &interactiveRects,
    const QVariantList &blurSpecs, bool blurEnabled) {
  if (!m_window) {
    return;
  }

  // 1. Dynamic input mask (always includes the top hotzone so pointer never
  // loses wake-up)
  QRect hz = hotzone.toAlignedRect();
  if (hz.isEmpty()) {
    hz = QRect(0, 0, 1, 1);
  }
  QRegion inputRegion(hz);

  QList<QRect> parsedInteractive;
  parsedInteractive.reserve(interactiveRects.size());
  int mainPanelTop = 0;

  for (const QVariant &item : interactiveRects) {
    const QVariantMap map = item.toMap();
    const QRect r = QRectF(map.value(QStringLiteral("x")).toDouble(),
                           map.value(QStringLiteral("y")).toDouble(),
                           map.value(QStringLiteral("width")).toDouble(),
                           map.value(QStringLiteral("height")).toDouble())
                        .toAlignedRect();
    if (!r.isEmpty()) {
      inputRegion |= r;
      parsedInteractive.append(r);
      mainPanelTop = qMax(mainPanelTop, r.top());
    }
  }

  // Bridge vertical gaps between hotzone / top pills and the main panel when
  // expanded
  if (m_expanded && !parsedInteractive.isEmpty()) {
    if (mainPanelTop > hz.bottom()) {
      inputRegion |= QRect(hz.left(), hz.bottom(), hz.width(),
                           mainPanelTop - hz.bottom() + 4);
    }
    for (const QRect &r : std::as_const(parsedInteractive)) {
      if (r.bottom() < mainPanelTop) {
        inputRegion |= QRect(r.left(), r.bottom(), r.width(),
                             mainPanelTop - r.bottom() + 4);
      }
    }
  }

  if (inputRegion != m_lastInputRegion) {
    m_lastInputRegion = inputRegion;
    m_window->setMask(inputRegion);
  }

  // 2. Compositor background blur regions (throttled during rapid motion, exact
  // on settle)
  const bool wantBlur = blurEnabled && m_blurEnabled &&
                        m_blurHelper.isAvailable() && !blurSpecs.isEmpty();
  if (!wantBlur) {
    m_blurSettleTimer.stop();
    if (m_blurActive) {
      m_blurHelper.setBlurRegion(m_window, false, QRegion());
      m_blurActive = false;
      m_lastBlurRegion = QRegion();
      m_lastBlurRects.clear();
    }
    return;
  }

  QRegion blurRegion;
  QList<QRect> currentRects;
  currentRects.reserve(blurSpecs.size());

  for (const QVariant &item : blurSpecs) {
    const QVariantMap map = item.toMap();
    const QRect r = QRectF(map.value(QStringLiteral("x")).toDouble(),
                           map.value(QStringLiteral("y")).toDouble(),
                           map.value(QStringLiteral("width")).toDouble(),
                           map.value(QStringLiteral("height")).toDouble())
                        .toAlignedRect();
    const int radius = qRound(map.value(QStringLiteral("radius")).toDouble());
    if (r.width() > 2 && r.height() > 2) {
      currentRects.append(r);
      blurRegion |= BlurHelper::roundedRectRegion(r, radius);
    }
  }

  if (blurRegion.isEmpty()) {
    m_blurSettleTimer.stop();
    if (m_blurActive) {
      m_blurHelper.setBlurRegion(m_window, false, QRegion());
      m_blurActive = false;
      m_lastBlurRegion = QRegion();
      m_lastBlurRects.clear();
    }
    return;
  }

  m_pendingBlurRegion = blurRegion;
  m_pendingBlurEnable = true;

  bool significantChange =
      !m_blurActive || currentRects.size() != m_lastBlurRects.size();
  if (!significantChange) {
    for (int i = 0; i < currentRects.size(); ++i) {
      const QRect &a = currentRects.at(i);
      const QRect &b = m_lastBlurRects.at(i);
      if (qAbs(a.x() - b.x()) >= 2 || qAbs(a.y() - b.y()) >= 2 ||
          qAbs(a.width() - b.width()) >= 2 ||
          qAbs(a.height() - b.height()) >= 2) {
        significantChange = true;
        break;
      }
    }
  }

  if (significantChange && m_blurRateTimer.elapsed() >= 12) {
    m_blurHelper.setBlurRegion(m_window, true, blurRegion);
    m_blurActive = true;
    m_lastBlurRegion = blurRegion;
    m_lastBlurRects = currentRects;
    m_lastBlurSpecCount = currentRects.size();
    m_blurRateTimer.restart();
  }

  // Always schedule trailing exact flush so final resting state has
  // pixel-accurate blur
  m_blurSettleTimer.start();
}

void ShellController::flushBlurRegion() {
  if (!m_window || !m_pendingBlurEnable || !m_blurEnabled ||
      !m_blurHelper.isAvailable()) {
    return;
  }
  if (m_pendingBlurRegion != m_lastBlurRegion || !m_blurActive) {
    m_blurHelper.setBlurRegion(m_window, true, m_pendingBlurRegion);
    m_blurActive = true;
    m_lastBlurRegion = m_pendingBlurRegion;
  }
}

void ShellController::pushToast(const QVariantMap &payload) {
  QVariantMap data = payload;
  if (!data.contains(QStringLiteral("title"))) {
    data.insert(QStringLiteral("title"), QStringLiteral("Future Island"));
  }
  const int ttl = data.value(QStringLiteral("ttl"), 3500).toInt();

  m_toastData = data;
  m_toastVisible = true;
  Q_EMIT toastChanged();

  if (ttl > 0) {
    m_toastTimer.start(ttl);
  } else {
    m_toastTimer.stop();
  }
}

void ShellController::dismissToast() {
  m_toastTimer.stop();
  if (!m_toastVisible) {
    return;
  }
  m_toastVisible = false;
  Q_EMIT toastChanged();
}

void ShellController::trimMemory() {
  if (m_engine) {
    m_engine->collectGarbage();
    m_engine->trimComponentCache();
  }
  QPixmapCache::clear();
#ifdef __GLIBC__
  malloc_trim(0);
#endif
  refreshMemoryStats();
}

double ShellController::refreshMemoryStats() {
  const MemoryStats stats = readProcessMemoryStats();
  if (!qFuzzyCompare(m_rssMb, stats.rssMb) ||
      !qFuzzyCompare(m_pssMb, stats.pssMb) ||
      !qFuzzyCompare(m_privateMb, stats.privateMb)) {
    m_rssMb = stats.rssMb;
    m_pssMb = stats.pssMb;
    m_privateMb = stats.privateMb;
    Q_EMIT rssMbChanged();
  }
  return m_rssMb;
}

ShellController::MemoryStats ShellController::readProcessMemoryStats() const {
  MemoryStats stats;
  auto round1 = [](double kb) -> double {
    return std::round((kb / 1024.0) * 10.0) / 10.0;
  };

  QFile rollup(QStringLiteral("/proc/self/smaps_rollup"));
  if (rollup.open(QIODevice::ReadOnly)) {
    const QList<QByteArray> lines = rollup.readAll().split('\n');
    double rssKb = 0.0;
    double pssKb = 0.0;
    double privCleanKb = 0.0;
    double privDirtyKb = 0.0;
    for (const QByteArray &line : lines) {
      const QList<QByteArray> parts = line.simplified().split(' ');
      if (parts.size() < 2) {
        continue;
      }
      bool ok = false;
      const double val = parts.at(1).toDouble(&ok);
      if (!ok) {
        continue;
      }
      if (parts.first() == "Rss:") {
        rssKb = val;
      } else if (parts.first() == "Pss:") {
        pssKb = val;
      } else if (parts.first() == "Private_Clean:") {
        privCleanKb = val;
      } else if (parts.first() == "Private_Dirty:") {
        privDirtyKb = val;
      }
    }
    if (rssKb > 0.0) {
      stats.rssMb = round1(rssKb);
      stats.pssMb = round1(pssKb);
      stats.privateMb = round1(privCleanKb + privDirtyKb);
      return stats;
    }
  }

  QFile file(QStringLiteral("/proc/self/statm"));
  if (!file.open(QIODevice::ReadOnly)) {
    return stats;
  }
  const QList<QByteArray> parts = file.readAll().trimmed().split(' ');
  if (parts.size() < 2) {
    return stats;
  }
  bool ok = false;
  const qulonglong residentPages = parts.at(1).toULongLong(&ok);
  if (!ok) {
    return stats;
  }
  const long pageSize = sysconf(_SC_PAGESIZE);
  const double bytes = static_cast<double>(residentPages) *
                       static_cast<double>(pageSize > 0 ? pageSize : 4096);
  stats.rssMb = std::round((bytes / (1024.0 * 1024.0)) * 10.0) / 10.0;
  return stats;
}
