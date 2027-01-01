#pragma once

#include <QObject>
#include <QQmlExtensionPlugin>
#include <QQuickItem>
#include <QRegion>

class KGlassBlurHelper : public QObject
{
    Q_OBJECT

public:
    explicit KGlassBlurHelper(QObject *parent = nullptr);

    Q_INVOKABLE bool isBlurAvailable() const;
    Q_INVOKABLE bool isContrastAvailable() const;

    Q_INVOKABLE bool applyBlur(QQuickItem *item,
                               int radius,
                               int shadowPad = 0,
                               bool enableContrast = true,
                               qreal contrast = 1.05,
                               qreal intensity = 1.05,
                               qreal saturation = 1.15);

    Q_INVOKABLE void clearBlur(QQuickItem *item);

    static QRegion roundedRectRegion(int x, int y, int w, int h, int radius);
};

class KGlassBlurPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)

public:
    void registerTypes(const char *uri) override;
};
