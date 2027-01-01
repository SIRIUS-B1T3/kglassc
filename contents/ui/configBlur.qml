import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support

KCM.SimpleKCM {
    id: blurPage

    property alias cfg_backgroundStyle: bgBox.currentIndex
    property alias cfg_blurEnabled: blurEnabledCheck.checked
    property alias cfg_blurContrast: blurContrastSlider.value
    property alias cfg_blurIntensity: blurIntensitySlider.value
    property alias cfg_blurSaturation: blurSaturationSlider.value
    property alias cfg_wallpaperBlurAmount: wallpaperBlurSlider.value

    property int kwinBlurStrength: 10
    property int kwinNoiseStrength: 2
    property bool _kwinLoaded: false

    P5Support.DataSource {
        id: kwinExec
        engine: "executable"
        connectedSources: []
        onNewData: function(src, data) {
            kwinExec.disconnectSource(src);
            if (src.indexOf("##READ_KWIN_BLUR##") >= 0) {
                var lines = (data["stdout"] || "").trim().split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var l = lines[i].trim();
                    if (l.indexOf("STRENGTH=") === 0) {
                        var v = parseInt(l.substring(9), 10);
                        if (!isNaN(v) && v >= 1 && v <= 15) blurPage.kwinBlurStrength = v;
                    } else if (l.indexOf("NOISE=") === 0) {
                        var n = parseInt(l.substring(6), 10);
                        if (!isNaN(n) && n >= 0 && n <= 14) blurPage.kwinNoiseStrength = n;
                    }
                }
                blurPage._kwinLoaded = true;
            }
        }
    }

    Timer {
        id: kwinApplyTimer
        interval: 140
        repeat: false
        onTriggered: {
            var s = Math.max(1, Math.min(15, Math.round(blurPage.kwinBlurStrength)));
            var n = Math.max(0, Math.min(14, Math.round(blurPage.kwinNoiseStrength)));
            var cmd = "kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength " + s
                    + " && kwriteconfig6 --file kwinrc --group Effect-blur --key NoiseStrength " + n
                    + " && qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect blur >/dev/null 2>&1 || true";
            kwinExec.connectSource(cmd);
        }
    }

    Component.onCompleted: {
        kwinExec.connectSource(
            "echo '##READ_KWIN_BLUR##';" +
            " echo \"STRENGTH=$(kreadconfig6 --file kwinrc --group Effect-blur --key BlurStrength 2>/dev/null)\";" +
            " echo \"NOISE=$(kreadconfig6 --file kwinrc --group Effect-blur --key NoiseStrength 2>/dev/null)\""
        );
    }

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Arka plan")
        }

        QQC2.ComboBox {
            id: bgBox
            Kirigami.FormData.label: i18n("Kart arka planı:")
            model: [
                i18n("KDE Varsayılan (Plasma teması)"),
                i18n("Özelleştirilebilir Kart (canlı yuvarlak blur)")
            ]
        }

        QQC2.CheckBox {
            id: blurEnabledCheck
            visible: bgBox.currentIndex === 1
            Kirigami.FormData.label: i18n("Canlı blur:")
            text: i18n("Yuvarlak köşeli KWin blur ve duvar kâğıdı bulanıklığını etkinleştir")
        }

        RowLayout {
            visible: bgBox.currentIndex === 1 && blurEnabledCheck.checked
            Kirigami.FormData.label: i18n("Masaüstü cam bulanıklığı:")
            QQC2.Slider { id: wallpaperBlurSlider; from: 0.0; to: 1.0; stepSize: 0.05 }
            QQC2.Label { text: "%" + Math.round(wallpaperBlurSlider.value * 100); Layout.minimumWidth: 42 }
        }

        RowLayout {
            visible: bgBox.currentIndex === 1 && blurEnabledCheck.checked
            Kirigami.FormData.label: i18n("Canlı blur kontrastı:")
            QQC2.Slider { id: blurContrastSlider; from: 0.5; to: 2.0; stepSize: 0.05 }
            QQC2.Label { text: blurContrastSlider.value.toFixed(2); Layout.minimumWidth: 42 }
        }

        RowLayout {
            visible: bgBox.currentIndex === 1 && blurEnabledCheck.checked
            Kirigami.FormData.label: i18n("Canlı blur yoğunluğu:")
            QQC2.Slider { id: blurIntensitySlider; from: 0.5; to: 2.0; stepSize: 0.05 }
            QQC2.Label { text: blurIntensitySlider.value.toFixed(2); Layout.minimumWidth: 42 }
        }

        RowLayout {
            visible: bgBox.currentIndex === 1 && blurEnabledCheck.checked
            Kirigami.FormData.label: i18n("Canlı blur doygunluğu:")
            QQC2.Slider { id: blurSaturationSlider; from: 0.5; to: 2.5; stepSize: 0.05 }
            QQC2.Label { text: blurSaturationSlider.value.toFixed(2); Layout.minimumWidth: 42 }
        }

        RowLayout {
            visible: bgBox.currentIndex === 1 && blurEnabledCheck.checked
            Kirigami.FormData.label: i18n("KWin blur gücü:")
            QQC2.Slider {
                from: 1; to: 15; stepSize: 1
                value: blurPage.kwinBlurStrength
                onMoved: {
                    blurPage.kwinBlurStrength = Math.round(value);
                    if (blurPage._kwinLoaded) kwinApplyTimer.restart();
                }
            }
            QQC2.Label { text: blurPage.kwinBlurStrength + " / 15"; Layout.minimumWidth: 48 }
        }

        RowLayout {
            visible: bgBox.currentIndex === 1 && blurEnabledCheck.checked
            Kirigami.FormData.label: i18n("KWin kumlanma (noise):")
            QQC2.Slider {
                from: 0; to: 14; stepSize: 1
                value: blurPage.kwinNoiseStrength
                onMoved: {
                    blurPage.kwinNoiseStrength = Math.round(value);
                    if (blurPage._kwinLoaded) kwinApplyTimer.restart();
                }
            }
            QQC2.Label { text: blurPage.kwinNoiseStrength + " / 14"; Layout.minimumWidth: 48 }
        }

        QQC2.Button {
            visible: bgBox.currentIndex === 1
            text: i18n("Varsayılanlara Sıfırla")
            icon.name: "edit-reset"
            onClicked: {
                blurEnabledCheck.checked = true;
                wallpaperBlurSlider.value = 1.0;
                blurContrastSlider.value = 1.05;
                blurIntensitySlider.value = 1.00;
                blurSaturationSlider.value = 1.15;
                blurPage.kwinBlurStrength = 10;
                blurPage.kwinNoiseStrength = 2;
                kwinApplyTimer.restart();
            }
        }
    }
}
