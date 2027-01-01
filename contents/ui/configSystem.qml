import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasmoid

// SIRIUS-B1T3/kglassappstarter güncelleme arayüzü — sürüm listesi, güncelleme, geri alma ve yerel yedek yönetimi
KCM.SimpleKCM {
    id: page

    property alias cfg_updateRepo: repoField.text
    property alias cfg_autoCheckUpdates: autoCheckBox.checked
    property alias cfg_autoInstallUpdates: autoInstallBox.checked
    property alias cfg_createBackup: backupBox.checked

    Updater {
        id: updater
        repo: repoField.text || "SIRIUS-B1T3/kglassc"
        currentVersion: (Plasmoid && Plasmoid.metaData && Plasmoid.metaData.version)
                        ? Plasmoid.metaData.version
                        : "1.3.0"
        createBackup: backupBox.checked
    }

    Component.onCompleted: {
        updater.refreshBackups();
        updater.checkUpdates(false);
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        // ── Mevcut Sürüm ve Denetim Kartı ──
        Kirigami.AbstractCard {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 32
            contentItem: ColumnLayout {
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 2

                        QQC2.Label {
                            text: i18n("Yüklü Sürüm: v%1", updater.currentVersion)
                            font.bold: true
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize + 1
                        }
                        QQC2.Label {
                            visible: updater.statusText !== ""
                            text: updater.statusText
                            opacity: 0.78
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        QQC2.Label {
                            visible: updater.errorText !== ""
                            text: updater.errorText
                            color: Kirigami.Theme.negativeTextColor
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }

                    QQC2.Button {
                        visible: updater.needsRestart
                        text: i18n("Plasma'yı Yenile")
                        icon.name: "system-reboot"
                        onClicked: updater.restartPlasma()
                    }

                    QQC2.Button {
                        text: updater.checking ? i18n("Denetleniyor…") : i18n("Güncellemeleri Denetle")
                        icon.name: "view-refresh"
                        highlighted: true
                        enabled: !updater.checking && !updater.installing
                        onClicked: updater.checkUpdates(false)
                    }
                }
            }
        }

        // ── Otomatik Güncelleme Ayarları ──
        Kirigami.FormLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 32

            QQC2.CheckBox {
                id: autoCheckBox
                Kirigami.FormData.label: i18n("Otomatik denetim:")
                text: i18n("Başlangıçta ve belirli aralıklarla yeni sürüm kontrol et")
            }
            QQC2.CheckBox {
                id: autoInstallBox
                Kirigami.FormData.label: i18n("Otomatik kurulum:")
                text: i18n("Yeni sürüm bulunduğunda otomatik güncelle")
                enabled: autoCheckBox.checked
            }
            QQC2.CheckBox {
                id: backupBox
                Kirigami.FormData.label: i18n("Yerel yedek:")
                text: i18n("Güncellemeden önce mevcut sürümü yedekle (son 3 sürüm)")
            }
            QQC2.TextField {
                id: repoField
                Kirigami.FormData.label: i18n("GitHub deposu:")
                placeholderText: "SIRIUS-B1T3/kglassc"
                Layout.fillWidth: true
            }
            QQC2.Label {
                Kirigami.FormData.label: i18n("Merkezi config:")
                text: "~/.config/kglassc/config.json"
                font.family: "Monospace"
                opacity: 0.78
            }
        }

        // ── GitHub Sürümleri (Releases) ──
        QQC2.Label {
            visible: updater.releases.length > 0
            text: i18n("Yayınlanan Sürümler (%1)", updater.releases.length)
            font.bold: true
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 32
        }

        Repeater {
            model: updater.releases

            delegate: Kirigami.AbstractCard {
                id: relCard
                required property var modelData
                readonly property int cmp: updater.compareVersions(modelData.version, updater.currentVersion)
                readonly property bool isCurrent: cmp === 0

                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 32

                contentItem: RowLayout {
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 6

                            QQC2.Label {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: relCard.modelData.name || relCard.modelData.tag
                                font.bold: true
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Rectangle {
                                visible: relCard.isCurrent
                                Layout.fillWidth: false
                                implicitWidth: curLbl.implicitWidth + 12
                                implicitHeight: 20
                                radius: 10
                                color: Qt.alpha(Kirigami.Theme.positiveTextColor, 0.16)

                                QQC2.Label {
                                    id: curLbl
                                    anchors.centerIn: parent
                                    text: i18n("Yüklü")
                                    font.pixelSize: 11
                                    color: Kirigami.Theme.positiveTextColor
                                }
                            }

                            QQC2.Label {
                                visible: relCard.modelData.publishedAt !== ""
                                Layout.fillWidth: false
                                text: relCard.modelData.publishedAt
                                opacity: 0.55
                                font.pixelSize: 11
                            }
                        }

                        QQC2.Label {
                            visible: relCard.modelData.body !== ""
                            text: relCard.modelData.body.split("\n").slice(0, 3).join("\n")
                            opacity: 0.75
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                        }
                    }

                    QQC2.Button {
                        Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                        Layout.fillWidth: false
                        text: updater.installing
                              ? i18n("Kuruluyor…")
                              : (relCard.isCurrent
                                 ? i18n("Yeniden Kur")
                                 : (relCard.cmp > 0 ? i18n("Güncelle") : i18n("Bu sürüme dön")))
                        highlighted: relCard.cmp > 0
                        icon.name: relCard.cmp > 0 ? "download" : "edit-undo"
                        enabled: !updater.installing
                        onClicked: updater.installRelease(relCard.modelData)
                    }
                }
            }
        }

        // ── Yerel Yedekler (Çevrimdışı Geri Alma) ──
        RowLayout {
            visible: updater.localBackups.length > 0
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 32
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                QQC2.Label {
                    text: i18n("Yerel Yedekler") + (updater.backupsTotalSize !== "" ? " (" + updater.backupsTotalSize + ")" : "")
                    font.bold: true
                }
                QQC2.Label {
                    text: i18n("Konum: %1", updater.backupDir)
                    opacity: 0.65
                    font.pixelSize: 11
                    elide: Text.ElideMiddle
                    Layout.fillWidth: true
                }
            }

            QQC2.Button {
                text: i18n("Klasörü Aç")
                flat: true
                icon.name: "folder-open"
                onClicked: updater.openBackupDir()
            }

            QQC2.Button {
                text: i18n("Tümünü Sil")
                flat: true
                icon.name: "edit-delete"
                enabled: !updater.installing
                onClicked: updater.deleteAllBackups()
            }
        }

        Repeater {
            model: updater.localBackups

            delegate: Kirigami.AbstractCard {
                id: bakCard
                required property var modelData

                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 32

                contentItem: RowLayout {
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1

                        QQC2.Label {
                            text: i18n("Yedek Sürüm: v%1", bakCard.modelData.version)
                            font.bold: true
                        }
                        QQC2.Label {
                            visible: (bakCard.modelData.size || "") !== ""
                            text: i18n("Boyut: %1", bakCard.modelData.size)
                            opacity: 0.65
                            font.pixelSize: 11
                        }
                    }

                    QQC2.Button {
                        text: i18n("Geri Yükle")
                        icon.name: "edit-undo"
                        enabled: !updater.installing
                        onClicked: updater.restoreBackup(bakCard.modelData.version)
                    }

                    QQC2.Button {
                        text: i18n("Sil")
                        flat: true
                        icon.name: "edit-delete"
                        enabled: !updater.installing
                        onClicked: updater.deleteBackup(bakCard.modelData.version)
                    }
                }
            }
        }
    }
}
