#include "kglassblur.h"

#include <KWindowEffects>
#include <QEvent>
#include <QMetaObject>
#include <QPlatformSurfaceEvent>
#include <QTimer>
#include <QVarLengthArray>
#include <QtQml/qqml.h>
#include <algorithm>
#include <cmath>

namespace {

// Yatay tarama çizgileri (scanline QRect) + QRegion::setRects() ile yüksek performanslı yuvarlak bölge.
// Köşe anti-aliasing için görsel sınırdan 1px içeriden (inset) hesaplanır.
QRegion buildInsetRoundedRegion(int w, int h, int radius)
{
    const int iw = w - 2;
    const int ih = h - 2;
    if (iw <= 0 || ih <= 0) {
        return QRegion();
    }

    const int r = qBound(0, radius - 1, qMin(iw, ih) / 2);
    if (r <= 0) {
        return QRegion(1, 1, iw, ih);
    }

    QVarLengthArray<QRect, 128> rects;
    rects.reserve(r * 2 + 1);

    const double rf = static_cast<double>(r);

    // Üst köşe tarama satırları (yukarıdan aşağı sıralı)
    for (int i = 0; i < r; ++i) {
        const double dy = rf - (i + 0.5);
        const double dx = rf - std::sqrt(std::max(0.0, rf * rf - dy * dy));
        const int inset = static_cast<int>(std::ceil(dx));
        const int spanW = iw - 2 * inset;
        if (spanW > 0) {
            rects.append(QRect(1 + inset, 1 + i, spanW, 1));
        }
    }

    // Orta gövde (tek QRect)
    const int midH = ih - 2 * r;
    if (midH > 0) {
        rects.append(QRect(1, 1 + r, iw, midH));
    }

    // Alt köşe tarama satırları (yukarıdan aşağı sıralı)
    for (int i = r - 1; i >= 0; --i) {
        const double dy = rf - (i + 0.5);
        const double dx = rf - std::sqrt(std::max(0.0, rf * rf - dy * dy));
        const int inset = static_cast<int>(std::ceil(dx));
        const int spanW = iw - 2 * inset;
        if (spanW > 0) {
            rects.append(QRect(1 + inset, 1 + ih - 1 - i, spanW, 1));
        }
    }

    QRegion region;
    if (!rects.isEmpty()) {
        region.setRects(rects.constData(), rects.size());
    }
    return region;
}

} // namespace

BlurHelper::BlurHelper(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(QQuickItem::ItemHasContents, false);
}

BlurHelper::~BlurHelper()
{
    detachWindow(m_window.data(), true);
}

void BlurHelper::setBlurEnabled(bool enabled)
{
    if (m_blurEnabled == enabled) {
        return;
    }
    m_blurEnabled = enabled;
    emit blurEnabledChanged();
    if (!m_blurEnabled) {
        clearBlur(m_window.data());
    } else {
        m_forceNextPolish = true;
        polish();
    }
}

void BlurHelper::setRadius(int radius)
{
    const int clamped = qMax(0, radius);
    if (m_radius == clamped) {
        return;
    }
    m_radius = clamped;
    emit radiusChanged();
    polish();
}

void BlurHelper::setContrast(qreal contrast)
{
    const qreal c = qBound(0.2, contrast, 3.0);
    if (qFuzzyCompare(m_contrast, c)) {
        return;
    }
    m_contrast = c;
    emit contrastChanged();
    polish();
}

void BlurHelper::setIntensity(qreal intensity)
{
    const qreal v = qBound(0.2, intensity, 2.5);
    if (qFuzzyCompare(m_intensity, v)) {
        return;
    }
    m_intensity = v;
    emit intensityChanged();
    polish();
}

void BlurHelper::setSaturation(qreal saturation)
{
    const qreal s = qBound(0.0, saturation, 3.0);
    if (qFuzzyCompare(m_saturation, s)) {
        return;
    }
    m_saturation = s;
    emit saturationChanged();
    polish();
}

bool BlurHelper::isBlurAvailable() const
{
    return KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
}

void BlurHelper::reapply()
{
    m_forceNextPolish = true;
    polish();
}

void BlurHelper::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.width() > 0.0 && newGeometry.height() > 0.0) {
        polish();
    }
}

void BlurHelper::itemChange(ItemChange change, const ItemChangeData &value)
{
    QQuickItem::itemChange(change, value);
    if (change == ItemSceneChange) {
        if (m_window.data() != value.window) {
            detachWindow(m_window.data(), false);
            attachWindow(value.window);
        }
    } else if (change == ItemVisibleHasChanged) {
        if (value.boolValue && m_blurEnabled) {
            m_forceNextPolish = true;
            polish();
        }
    }
}

void BlurHelper::attachWindow(QQuickWindow *win)
{
    m_window = win;
    m_hasApplied = false;
    if (!win) {
        return;
    }
    win->installEventFilter(this);
    connect(win, &QQuickWindow::visibleChanged, this, [this](bool vis) {
        if (vis && m_blurEnabled) {
            m_forceNextPolish = true;
            polish();
            QTimer::singleShot(50, this, [this]() {
                if (m_window && m_window->isVisible() && m_blurEnabled) {
                    applyBlur(true);
                }
            });
        }
    }, Qt::UniqueConnection);

    if (win->isVisible() && m_blurEnabled) {
        m_forceNextPolish = true;
        polish();
    }
}

void BlurHelper::detachWindow(QQuickWindow *win, bool clearEffects)
{
    if (!win) {
        return;
    }
    win->removeEventFilter(this);
    disconnect(win, nullptr, this, nullptr);
    if (clearEffects) {
        clearBlur(win);
    }
}

bool BlurHelper::eventFilter(QObject *watched, QEvent *event)
{
    if (watched == m_window.data()) {
        switch (event->type()) {
        case QEvent::PlatformSurface: {
            auto *se = static_cast<QPlatformSurfaceEvent *>(event);
            if (se->surfaceEventType() == QPlatformSurfaceEvent::SurfaceCreated) {
                if (m_blurEnabled) {
                    m_hasApplied = false;
                    m_forceNextPolish = true;
                    polish();
                }
            }
            break;
        }
        case QEvent::Show:
        case QEvent::Expose: {
            if (m_blurEnabled && m_window && m_window->isVisible()) {
                m_hasApplied = false;
                QMetaObject::invokeMethod(this, [this]() {
                    if (m_blurEnabled && m_window && m_window->isVisible()) {
                        applyBlur(true);
                    }
                }, Qt::QueuedConnection);
                QTimer::singleShot(60, this, [this]() {
                    if (m_blurEnabled && m_window && m_window->isVisible()) {
                        applyBlur(true);
                    }
                });
            }
            break;
        }
        case QEvent::ThemeChange:
        case QEvent::PaletteChange:
        case QEvent::ApplicationPaletteChange: {
            if (m_blurEnabled && m_window && m_window->isVisible()) {
                QMetaObject::invokeMethod(this, [this]() {
                    if (m_blurEnabled && m_window && m_window->isVisible()) {
                        applyBlur(true);
                    }
                }, Qt::QueuedConnection);
                QTimer::singleShot(60, this, [this]() {
                    if (m_blurEnabled && m_window && m_window->isVisible()) {
                        applyBlur(true);
                    }
                });
            }
            break;
        }
        default:
            break;
        }
    }
    return QQuickItem::eventFilter(watched, event);
}

void BlurHelper::ensureCachedRegion(int w, int h, int r)
{
    if (m_cachedW == w && m_cachedH == h && m_cachedR == r) {
        return;
    }
    m_cachedW = w;
    m_cachedH = h;
    m_cachedR = r;
    m_cachedRegion = buildInsetRoundedRegion(w, h, r);
}

void BlurHelper::updatePolish()
{
    const bool force = m_forceNextPolish;
    m_forceNextPolish = false;
    applyBlur(force);
}

void BlurHelper::applyBlur(bool force)
{
    if (!m_blurEnabled || !m_window || !m_window->isVisible() || !isVisible()) {
        return;
    }

    const int w = qRound(width());
    const int h = qRound(height());
    if (w <= 0 || h <= 0) {
        return;
    }

    ensureCachedRegion(w, h, m_radius);
    const QPoint origin = mapToScene(QPointF(0.0, 0.0)).toPoint();
    const QRegion windowRegion = m_cachedRegion.translated(origin);

    if (!force && m_hasApplied
        && m_lastAppliedRegion == windowRegion
        && qFuzzyCompare(m_lastContrast, m_contrast)
        && qFuzzyCompare(m_lastIntensity, m_intensity)
        && qFuzzyCompare(m_lastSaturation, m_saturation)) {
        return;
    }

    KWindowEffects::enableBlurBehind(m_window.data(), true, windowRegion);
    KWindowEffects::enableBackgroundContrast(
        m_window.data(),
        true,
        m_contrast,
        m_intensity,
        m_saturation,
        windowRegion
    );

    m_lastAppliedRegion = windowRegion;
    m_lastContrast = m_contrast;
    m_lastIntensity = m_intensity;
    m_lastSaturation = m_saturation;
    m_hasApplied = true;
}

void BlurHelper::clearBlur(QWindow *win)
{
    if (win) {
        KWindowEffects::enableBlurBehind(win, false);
        KWindowEffects::enableBackgroundContrast(win, false);
    }
    m_hasApplied = false;
    m_lastAppliedRegion = QRegion();
}

void KGlassBlurPlugin::registerTypes(const char *uri)
{
    qmlRegisterType<BlurHelper>(uri, 1, 0, "BlurHelper");
}
