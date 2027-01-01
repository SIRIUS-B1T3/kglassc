import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: "Genel & Kart"
        icon: "preferences-desktop-theme"
        source: "configGeneral.qml"
    }
    ConfigCategory {
        name: "Blur & Efektler"
        icon: "preferences-desktop-effects"
        source: "configBlur.qml"
    }
    ConfigCategory {
        name: "Saat Bloğu"
        icon: "preferences-system-time"
        source: "configClock.qml"
    }
    ConfigCategory {
        name: "Tarih Bloğu"
        icon: "view-calendar"
        source: "configDate.qml"
    }
    ConfigCategory {
        name: "Hava Durumu"
        icon: "weather-clouds"
        source: "configWeather.qml"
    }
    ConfigCategory {
        name: "Sistem & Güncelleme"
        icon: "system-software-update"
        source: "configSystem.qml"
    }
}