#include "kglasscblurplugin.h"

#include <KWindowEffects>
#include <QPointF>
#include <QQuickWindow>
#include <QRect>
#include <QtMath>
#include <qqml.h>

#include <algorithm>
#include <cmath>

KGlassBlurHelper::KGlassBlurHelper(QObject *parent)
    : QObject(parent)
{
}

bool KGlassBlurHelper::isBlurAvailable() const
{
    return KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
}

bool KGlassBlurHelper::isContrastAvailable() const
{
    return KWindowEffects::isEffectAvailable(KWindowEffects::BackgroundContrast);
}

QRegion KGlassBlurHelper::roundedRectRegion(int x, int y, int w, int h, int r)
{
    QRegion region;
    if (w <= 0 || h <= 0) {
        return region;
    }

    const int radius = std::clamp(r, 0, std::min(w, h) / 2);

    // Middle full-width band
    const int midH = h - 2 * radius;
    if (midH > 0) {
        region += QRect(x, y + radius, w, midH);
    }

    // Exact per-scanline circular corner masking (no polygon approximation)
    const double rSq = static_cast<double>(radius) * static_cast<double>(radius);
    for (int i = 0; i < radius; ++i) {
        const double dy = static_cast<double>(radius) - (static_cast<double>(i) + 0.5);
        const double dx = static_cast<double>(radius) - std::sqrt(std::max(0.0, rSq - dy * dy));
        const int inset = static_cast<int>(std::ceil(dx));
        const int spanW = w - 2 * inset;
        if (spanW > 0) {
            region += QRect(x + inset, y + i, spanW, 1);
            region += QRect(x + inset, y + h - 1 - i, spanW, 1);
        }
    }

    return region;
}

bool KGlassBlurHelper::applyBlur(QQuickItem *item,
                                 int radius,
                                 int shadowPad,
                                 bool enableContrast,
                                 qreal contrast,
                                 qreal intensity,
                                 qreal saturation)
{
    if (!item) {
        return false;
    }

    QQuickWindow *win = item->window();
    if (!win || !win->isVisible()) {
        return false;
    }

    if (!KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind)) {
        return false;
    }

    // Logical pixel coordinates (device-independent pixels, no manual HiDPI scaling)
    const QPointF origin = item->mapToScene(QPointF(0.0, 0.0));
    const int pad = std::max(0, shadowPad);
    const int x = qRound(origin.x()) + pad;
    const int y = qRound(origin.y()) + pad;
    const int w = qRound(item->width()) - 2 * pad;
    const int h = qRound(item->height()) - 2 * pad;

    if (w <= 0 || h <= 0) {
        return false;
    }

    const QRegion region = roundedRectRegion(x, y, w, h, radius);
    if (region.isEmpty()) {
        return false;
    }

    KWindowEffects::enableBlurBehind(win, true, region);

    if (enableContrast && KWindowEffects::isEffectAvailable(KWindowEffects::BackgroundContrast)) {
        const qreal c = qBound<qreal>(0.2, contrast, 3.0);
        const qreal in = qBound<qreal>(0.2, intensity, 2.5);
        const qreal s = qBound<qreal>(0.0, saturation, 3.0);
        KWindowEffects::enableBackgroundContrast(win, true, c, in, s, region);
    }

    return true;
}

void KGlassBlurHelper::clearBlur(QQuickItem *item)
{
    if (!item) {
        return;
    }
    QQuickWindow *win = item->window();
    if (!win) {
        return;
    }
    KWindowEffects::enableBlurBehind(win, false);
    if (KWindowEffects::isEffectAvailable(KWindowEffects::BackgroundContrast)) {
        KWindowEffects::enableBackgroundContrast(win, false);
    }
}

void KGlassBlurPlugin::registerTypes(const char *uri)
{
    qmlRegisterType<KGlassBlurHelper>(uri, 1, 0, "BlurBehindHelper");
}
