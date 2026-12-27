import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    property alias cfg_autoCheckUpdates: autoCheckSwitch.checked

    property string installedVersion: (typeof plasmoid !== "undefined" && plasmoid.metaData && plasmoid.metaData.version)
                                      ? plasmoid.metaData.version
                                      : "1.1.2"
    property string latestTag: ""
    property string releaseUrl: "https://github.com/SIRIUS-B1T3/kglassc/releases"
    property string statusText: i18n("Henüz kontrol edilmedi.")
    property bool isChecking: false

    function compareVersions(a, b) {
        var pa = String(a || "0").replace(/^v/i, "").split(".");
        var pb = String(b || "0").replace(/^v/i, "").split(".");
        var len = Math.max(pa.length, pb.length);
        for (var i = 0; i < len; i++) {
            var na = parseInt(pa[i] || "0", 10) || 0;
            var nb = parseInt(pb[i] || "0", 10) || 0;
            if (na > nb) return 1;
            if (na < nb) return -1;
        }
        return 0;
    }

    function checkRelease() {
        isChecking = true;
        statusText = i18n("GitHub sürümleri kontrol ediliyor...");
        var xhr = new XMLHttpRequest();
        xhr.open("GET", "https://api.github.com/repos/SIRIUS-B1T3/kglassc/releases/latest");
        xhr.setRequestHeader("Accept", "application/vnd.github+json");
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            isChecking = false;
            if (xhr.status === 200) {
                try {
                    var res = JSON.parse(xhr.responseText);
                    latestTag = res.tag_name || "";
                    if (res.html_url) releaseUrl = res.html_url;
                    if (compareVersions(latestTag, installedVersion) > 0) {
                        statusText = i18n("Yeni sürüm mevcut: %1 (Kurulu: v%2)", latestTag, installedVersion);
                    } else {
                        statusText = i18n("Güncelsiniz (v%1).", installedVersion);
                    }
                } catch (e) {
                    statusText = i18n("Sürüm bilgisi ayrıştırılamadı.");
                }
            } else if (xhr.status === 404) {
                statusText = i18n("Henüz yayınlanmış bir GitHub Release bulunamadı.");
            } else {
                statusText = i18n("Kontrol başarısız (HTTP %1).", xhr.status);
            }
        };
        xhr.send();
    }

    Component.onCompleted: checkRelease()

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Sürüm ve Otomatik Güncelleme")
        }

        QQC2.Label {
            Kirigami.FormData.label: i18n("Kurulu Sürüm:")
            text: "v" + root.installedVersion
            font.weight: Font.DemiBold
        }

        QQC2.Label {
            Kirigami.FormData.label: i18n("Son Sürüm Durumu:")
            text: root.statusText
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        RowLayout {
            spacing: 8
            QQC2.Button {
                text: root.isChecking ? i18n("Kontrol ediliyor...") : i18n("Güncellemeleri Denetle")
                enabled: !root.isChecking
                icon.name: "view-refresh"
                onClicked: root.checkRelease()
            }
            QQC2.Button {
                text: i18n("Releases Sayfasını Aç")
                icon.name: "internet-web-browser"
                onClicked: Qt.openUrlExternally(root.releaseUrl)
            }
        }

        QQC2.CheckBox {
            id: autoCheckSwitch
            Kirigami.FormData.label: i18n("Otomatik Denetim:")
            text: i18n("Yeni GitHub sürümlerini arka planda denetle ve rozet göster")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Merkezi Ayarlar ve Geri Alma (Rollback)")
        }

        QQC2.Label {
            Kirigami.FormData.label: i18n("Merkezi Config:")
            text: "~/.config/kglassc/config.json"
            font.family: "Monospace"
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            opacity: 0.85
            text: i18n("Tüm ayarlarınız merkezi config dosyasında saklanır; sürüm yükseltme veya geri alma sırasında varsayılana sıfırlanmaz.\n\nTerminal komutları:\n• Güncelle: ./scripts/updater.sh update\n• Geri Al: ./scripts/updater.sh rollback\n• Otomatik Zamanlayıcı: ./scripts/updater.sh enable-auto\n• Ayar Dışa/İçe Aktar: ./scripts/config-manager.py export | import")
        }
    }
}
