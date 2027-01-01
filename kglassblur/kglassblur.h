#pragma once

#include <QColor>
#include <QPointer>
#include <QQmlExtensionPlugin>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegion>

class BlurHelper : public QQuickItem
{
    Q_OBJECT
    Q_PROPERTY(bool blurEnabled READ blurEnabled WRITE setBlurEnabled NOTIFY blurEnabledChanged)
    Q_PROPERTY(int radius READ radius WRITE setRadius NOTIFY radiusChanged)
    Q_PROPERTY(qreal contrast READ contrast WRITE setContrast NOTIFY contrastChanged)
    Q_PROPERTY(qreal intensity READ intensity WRITE setIntensity NOTIFY intensityChanged)
    Q_PROPERTY(qreal saturation READ saturation WRITE setSaturation NOTIFY saturationChanged)
    Q_PROPERTY(bool blurAvailable READ isBlurAvailable CONSTANT)

public:
    explicit BlurHelper(QQuickItem *parent = nullptr);
    ~BlurHelper() override;

    bool blurEnabled() const { return m_blurEnabled; }
    void setBlurEnabled(bool enabled);

    int radius() const { return m_radius; }
    void setRadius(int radius);

    qreal contrast() const { return m_contrast; }
    void setContrast(qreal contrast);

    qreal intensity() const { return m_intensity; }
    void setIntensity(qreal intensity);

    qreal saturation() const { return m_saturation; }
    void setSaturation(qreal saturation);

    Q_INVOKABLE bool isBlurAvailable() const;
    Q_INVOKABLE void reapply();

signals:
    void blurEnabledChanged();
    void radiusChanged();
    void contrastChanged();
    void intensityChanged();
    void saturationChanged();

protected:
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;
    void updatePolish() override;
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void attachWindow(QQuickWindow *win);
    void detachWindow(QQuickWindow *win, bool clearEffects);
    void ensureCachedRegion(int w, int h, int r);
    void applyBlur(bool force);
    void clearBlur(QWindow *win);

    bool m_blurEnabled = true;
    int m_radius = 22;
    qreal m_contrast = 1.05;
    qreal m_intensity = 1.0;
    qreal m_saturation = 1.15;

    int m_cachedW = -1;
    int m_cachedH = -1;
    int m_cachedR = -1;
    QRegion m_cachedRegion;

    QPointer<QQuickWindow> m_window;
    QRegion m_lastAppliedRegion;
    qreal m_lastContrast = -1.0;
    qreal m_lastIntensity = -1.0;
    qreal m_lastSaturation = -1.0;
    bool m_hasApplied = false;
    bool m_forceNextPolish = false;
};

class KGlassBlurPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override;
};
