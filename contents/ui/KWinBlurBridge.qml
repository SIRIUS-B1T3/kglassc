import QtQuick
import "./kglasscblur" as KGlassBlur

Item {
    id: bridge
    visible: false

    property Item targetItem: null
    property int radius: 24
    property int shadowPad: 0
    property bool active: true
    property bool enableContrast: true
    property real contrast: 1.05
    property real intensity: 1.05
    property real saturation: 1.15
    property bool isDarkTheme: false

    readonly property bool blurAvailable: helper.isBlurAvailable()

    KGlassBlur.BlurBehindHelper {
        id: helper
    }

    function stopAllTimers() {
        settleTimer.stop();
        themeTimer60.stop();
        themeTimer380.stop();
        themeTimer900.stop();
    }

    function applyNow() {
        if (!targetItem || !active || !targetItem.visible) {
            return;
        }
        if (targetItem.width <= 0 || targetItem.height <= 0) {
            return;
        }
        helper.applyBlur(
            targetItem,
            Math.max(0, Math.round(radius)),
            Math.max(0, Math.round(shadowPad)),
            enableContrast,
            contrast,
            intensity,
            saturation
        );
    }

    function syncVisibility() {
        if (!targetItem) return;
        if (active && targetItem.visible) {
            Qt.callLater(applyNow);
            settleTimer.restart();
        } else {
            stopAllTimers();
            helper.clearBlur(targetItem);
        }
    }

    function scheduleThemeReapply() {
        if (!targetItem || !active || !targetItem.visible) return;
        themeTimer60.restart();
        themeTimer380.restart();
        themeTimer900.restart();
    }

    onTargetItemChanged: syncVisibility()
    onRadiusChanged: applyNow()
    onShadowPadChanged: applyNow()
    onActiveChanged: syncVisibility()
    onIsDarkThemeChanged: scheduleThemeReapply()

    Connections {
        target: bridge.targetItem
        enabled: bridge.targetItem !== null
        ignoreUnknownSignals: true
        function onVisibleChanged() { bridge.syncVisibility(); }
        function onWindowChanged() { bridge.syncVisibility(); }
        function onWidthChanged() { bridge.applyNow(); }
        function onHeightChanged() { bridge.applyNow(); }
        function onXChanged() { bridge.applyNow(); }
        function onYChanged() { bridge.applyNow(); }
    }

    Timer {
        id: settleTimer
        interval: 60
        repeat: false
        onTriggered: bridge.applyNow()
    }

    Timer {
        id: themeTimer60
        interval: 60
        repeat: false
        onTriggered: bridge.applyNow()
    }

    Timer {
        id: themeTimer380
        interval: 380
        repeat: false
        onTriggered: bridge.applyNow()
    }

    Timer {
        id: themeTimer900
        interval: 900
        repeat: false
        onTriggered: bridge.applyNow()
    }

    Component.onCompleted: syncVisibility()
    Component.onDestruction: {
        stopAllTimers();
        if (targetItem) helper.clearBlur(targetItem);
    }
}
