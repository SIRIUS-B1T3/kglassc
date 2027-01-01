import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami

// Duvar kâğıdı buzlu cam arka planı:
// Masaüstünde widget'ın altındaki gerçek duvar kâğıdı bölgesini kırpıp yuvarlak köşeli olarak bulanıklaştırır.
// Widget masaüstünde taşındığında veya boyutlandırıldığında global konumu canlı izleyip arka planı günceller.
Item {
    id: g
    property string wallpaper: ""
    property real radius: 28
    property real blurAmount: 1.0
    property bool active: true
    property point origin: Qt.point(0, 0)
    readonly property bool ready: wp.status === Image.Ready && wallpaper !== ""

    function update() {
        if (width <= 0 || height <= 0) return;
        try {
            var p = g.mapToGlobal(0, 0);
            var nx = Math.round(p.x - Screen.virtualX);
            var ny = Math.round(p.y - Screen.virtualY);
            if (Math.abs(nx - origin.x) >= 1 || Math.abs(ny - origin.y) >= 1) {
                origin = Qt.point(nx, ny);
                refresh.restart();
            }
        } catch (e) {}
    }

    onActiveChanged: if (active) { update(); settle.restart(); refresh.restart(); }
    onWallpaperChanged: refresh.restart()
    onWidthChanged: { update(); refresh.restart(); }
    onHeightChanged: { update(); refresh.restart(); }
    onXChanged: update()
    onYChanged: update()
    Component.onCompleted: { update(); settle.restart(); refresh.restart(); }

    // Widget masaüstünde sürüklendiğinde üst konteyner hareket ettiği için global konumu düzenli kontrol et
    Timer {
        id: posWatchTimer
        interval: 200
        running: g.active && g.visible && g.ready
        repeat: true
        onTriggered: g.update()
    }

    Timer { id: settle; interval: 400; onTriggered: { g.update(); ses.scheduleUpdate(); } }

    Image {
        id: wp
        x: 0; y: 0
        width: Screen.width
        height: Screen.height
        source: {
            if (!g.wallpaper) return "";
            if (g.wallpaper.indexOf("file://") === 0) return g.wallpaper;
            return "file://" + encodeURI(g.wallpaper);
        }
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize.height: Screen.height
    }

    ShaderEffectSource {
        id: ses
        sourceItem: wp
        hideSource: true
        visible: false
        live: false
        recursive: false
        sourceRect: Qt.rect(g.origin.x, g.origin.y, Math.max(1, g.width), Math.max(1, g.height))
        textureSize: Qt.size(Math.max(1, g.width / 2), Math.max(1, g.height / 2))
        onSourceRectChanged: scheduleUpdate()
    }

    Timer { id: refresh; interval: 30; onTriggered: ses.scheduleUpdate() }

    Connections {
        target: g
        function onOriginChanged() { refresh.restart(); }
        function onReadyChanged() { refresh.restart(); }
    }

    Rectangle {
        id: mask
        anchors.fill: parent
        radius: g.radius
        visible: false
        layer.enabled: true
        antialiasing: true
    }

    MultiEffect {
        anchors.fill: parent
        source: ses
        visible: g.active && g.ready && g.blurAmount > 0.01
        blurEnabled: true
        blur: g.blurAmount
        blurMax: 48
        saturation: 0.25
        brightness: 0.04
        maskEnabled: true
        maskSource: mask
        autoPaddingEnabled: false
    }
}
