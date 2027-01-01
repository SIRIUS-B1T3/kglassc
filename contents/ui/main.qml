import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    readonly property int backgroundStyle: Plasmoid.configuration.backgroundStyle !== undefined ? Plasmoid.configuration.backgroundStyle : 1
    Plasmoid.backgroundHints: backgroundStyle === 0 ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.NoBackground

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: Plasmoid.configuration.language === "en" ? "Refresh Weather" : "Hava Durumunu Yenile"
            icon.name: "view-refresh"
            onTriggered: {
                root.weatherRetryStep = 0;
                root.fetchWeatherData();
            }
        }
    ]

    implicitWidth: 380
    implicitHeight: 240

    // Kart Boyutuna Duyarlı (Responsive) Ölçekleme & 12x8 Mikro Izgara Matrisi
    readonly property int gridCols: 12
    readonly property int gridRows: 8
    readonly property int cardShadowPad: (backgroundStyle !== 0 && Plasmoid.configuration.cardShadow) ? 10 : 0
    readonly property real cardMinDim: Math.max(1, Math.min(root.width - cardShadowPad * 2, root.height - cardShadowPad * 2))
    readonly property real uiScale: Math.max(0.6, Math.min(2.2, Math.min(root.width / 380, root.height / 240)))
    readonly property real marginOffset: cardShadowPad + Math.max(4, Math.min(18, Math.round(cardMinDim * 0.042)))
    readonly property real cellWidth: Math.max(1, (root.width - (marginOffset * 2)) / gridCols)
    readonly property real cellHeight: Math.max(1, (root.height - (marginOffset * 2)) / gridRows)
    readonly property real effectiveCardRadius: Math.min(Plasmoid.configuration.cardRadius, cardMinDim / 2)

    // Aydınlık / Karanlık Sistem Teması Uyumu
    // themeMode: 0 = Otomatik (Sistem Paleti), 1 = Aydınlık, 2 = Karanlık, 3 = Özel Renkler
    SystemPalette {
        id: sysPalette
        colorGroup: SystemPalette.Active
    }

    Item {
        id: themeProbe
        visible: false
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
    }

    readonly property int themeMode: Plasmoid.configuration.themeMode !== undefined ? Plasmoid.configuration.themeMode : 0
    readonly property bool isCustomTheme: themeMode === 3
    readonly property bool systemIsDark: {
        // 1. Öncelik: Qt 6.5+ resmi renk şeması (KDE Plasma 6 XDG/QPA ile canlı güncellenir)
        if (Qt.styleHints && Qt.styleHints.colorScheme !== undefined) {
            if (Qt.styleHints.colorScheme === Qt.ColorScheme.Dark) return true;
            if (Qt.styleHints.colorScheme === Qt.ColorScheme.Light) return false;
        }
        // 2. Öncelik: Aktif sistem pencere paleti (SystemPalette)
        var win = sysPalette.window;
        var winLum = (0.299 * win.r + 0.587 * win.g + 0.114 * win.b);
        var txt = sysPalette.windowText;
        var txtLum = (0.299 * txt.r + 0.587 * txt.g + 0.114 * txt.b);
        if (Math.abs(winLum - txtLum) > 0.1) {
            return winLum < txtLum;
        }
        // 3. Yedek: Miras almayan Kirigami Window arka plan parlaklığı
        var bg = themeProbe.Kirigami.Theme.backgroundColor;
        return (0.299 * bg.r + 0.587 * bg.g + 0.114 * bg.b) < 0.5;
    }
    readonly property bool isDarkTheme: (themeMode === 2) || (themeMode === 0 && systemIsDark)

    // Otomatik modda doğrudan Plasma'nın canlı pencere rengini alır; köşe/opaklık/kenarlık/gölge ayarları her modda çalışır
    readonly property color effectiveCardColor: {
        if (isCustomTheme) return Plasmoid.configuration.cardColor;
        if (themeMode === 0) return sysPalette.window;
        return isDarkTheme ? "#1e2024" : "#f8fafc";
    }
    readonly property color effectiveCardColor2: {
        if (isCustomTheme) {
            return Plasmoid.configuration.cardColor2 !== undefined
                ? Plasmoid.configuration.cardColor2
                : Plasmoid.configuration.cardColor;
        }
        if (themeMode === 0) {
            return isDarkTheme ? Qt.lighter(sysPalette.window, 1.25) : Qt.darker(sysPalette.window, 1.08);
        }
        return isDarkTheme ? "#282b30" : "#e2e8f0";
    }
    readonly property color effectiveCardBorderColor: isCustomTheme
        ? Plasmoid.configuration.cardBorderColor
        : (isDarkTheme ? "#ffffff" : "#0f172a")
    readonly property real effectiveCardBorderAlpha: isCustomTheme ? 0.55 : (isDarkTheme ? 0.18 : 0.14)
    readonly property color effectiveTextColor: (themeMode === 0)
        ? sysPalette.windowText
        : (isDarkTheme ? "#f8fafc" : "#1e293b")
    readonly property color effectiveSubtleSurface: isDarkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)
    readonly property color effectiveCapsuleBorder: isDarkTheme ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12)
    readonly property color effectiveCardShadowColor: isDarkTheme ? Qt.rgba(0, 0, 0, 0.42) : Qt.rgba(0, 0, 0, 0.20)

    function isColorDark(c) {
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) < 0.52;
    }

    property string currentTemp: "--°C"
    property int currentWeatherCode: 0
    property bool isCurrentDay: true
    property string weatherIconSource: Qt.resolvedUrl("../icons/weather-few-clouds.svg")
    property string humidityIconSource: Qt.resolvedUrl("../icons/humidity.svg")
    property string windIconSource: Qt.resolvedUrl("../icons/wind.svg")
    property string windSpeed: "--"
    property string humidity: "--"
    property var currentTime: new Date()
    property var dailyForecast: []
    property bool weatherLoaded: false
    property bool isFetchingWeather: false
    property int weatherRetryStep: 0
    property var activeWeatherXhr: null
    readonly property string latestReleaseTag: updaterObj.latestRelease ? updaterObj.latestRelease.tag : ""
    readonly property bool updateAvailable: updaterObj.updateAvailable
    property bool releaseCheckDone: false
    property string activeWallpaperPath: ""

    // Merkezi ayar deposu (~/.config/kglassc/config.json)
    ConfigStore {
        id: cfgStore
        cfg: Plasmoid.configuration
    }

    // Tam özellikli GitHub Releases güncelleyici, otomatik kurulum & yerel yedek/geri alma yöneticisi
    Updater {
        id: updaterObj
        repo: Plasmoid.configuration.updateRepo || "SIRIUS-B1T3/kglassc"
        currentVersion: (Plasmoid && Plasmoid.metaData && Plasmoid.metaData.version)
                        ? Plasmoid.metaData.version
                        : "1.3.0"
        createBackup: Plasmoid.configuration.createBackup !== undefined ? Plasmoid.configuration.createBackup : true
        configStore: cfgStore
        onReleasesChanged: if (releases && releases.length > 0) root.releaseCheckDone = true
    }

    Timer {
        id: startupUpdateTimer
        interval: 5000
        running: Plasmoid.configuration.autoCheckUpdates && cfgStore.loaded
        repeat: false
        onTriggered: updaterObj.checkUpdates(!!Plasmoid.configuration.autoInstallUpdates)
    }

    Timer {
        id: periodicUpdateTimer
        interval: 2 * 60 * 60 * 1000
        running: Plasmoid.configuration.autoCheckUpdates && cfgStore.loaded
        repeat: true
        onTriggered: updaterObj.checkUpdates(!!Plasmoid.configuration.autoInstallUpdates)
    }

    function checkForReleaseUpdate() {
        if (!Plasmoid.configuration.autoCheckUpdates) return;
        updaterObj.checkUpdates(!!Plasmoid.configuration.autoInstallUpdates);
    }

    // Masaüstü duvar kâğıdını oku (GlassBackground.qml için)
    P5Support.DataSource {
        id: wpReader
        engine: "executable"
        connectedSources: []
        onNewData: function(src, data) {
            wpReader.disconnectSource(src);
            var out = (data["stdout"] || "").trim();
            if (out !== "" && out !== root.activeWallpaperPath) {
                root.activeWallpaperPath = out;
            }
        }
    }

    function refreshWallpaperPath() {
        var cmd = "python3 -c \"import os,re,pathlib; p=pathlib.Path.home()/'.config/plasma-org.kde.plasma.desktop-appletsrc'; " +
                  "t=p.read_text(encoding='utf-8',errors='ignore') if p.is_file() else ''; " +
                  "m=re.findall(r'^Image=(.+)$',t,re.M); " +
                  "img=(m[0].strip() if m else ''); " +
                  "img=img[7:] if img.startswith('file://') else img; " +
                  "p2=pathlib.Path(img); " +
                  "imgs=sorted((p2/'contents/images').glob('*')) if p2.is_dir() and (p2/'contents/images').is_dir() else []; " +
                  "print(str(imgs[-1]) if imgs else (str(p2) if p2.is_file() else ''))\"";
        wpReader.connectSource(cmd);
    }

    function scheduleWeatherRetry() {
        var delaysSec = [5, 10, 15, 25, 45, 60];
        var idx = Math.min(weatherRetryStep, delaysSec.length - 1);
        weatherRetryTimer.interval = delaysSec[idx] * 1000;
        weatherRetryStep = Math.min(weatherRetryStep + 1, delaysSec.length - 1);
        weatherRetryTimer.restart();
    }

    // Sinodik Ay Evresi Hesaplayıcı
    function getMoonPhaseIcon() {
        var base = Qt.resolvedUrl("../icons/");
        var refNewMoon = new Date(Date.UTC(2024, 0, 11, 11, 57, 0)).getTime();
        var now = currentTime.getTime();
        var diffDays = (now - refNewMoon) / (1000 * 60 * 60 * 24);
        var synodicMonth = 29.53058770576;
        var phase = (diffDays % synodicMonth);
        if (phase < 0) phase += synodicMonth;

        if (phase < 1.5 || phase >= 28.0) return base + "moon-new.svg";
        if (phase >= 1.5 && phase < 6.5)  return base + "moon-crescent.svg";
        if (phase >= 6.5 && phase < 9.5)  return base + "moon-quarter.svg";
        if (phase >= 9.5 && phase < 13.5) return base + "moon-gibbous.svg";
        if (phase >= 13.5 && phase < 16.5) return base + "moon-full.svg";
        if (phase >= 16.5 && phase < 20.5) return base + "moon-gibbous.svg";
        if (phase >= 20.5 && phase < 23.5) return base + "moon-quarter.svg";
        return base + "moon-crescent.svg";
    }

    // Gündüz / Gece Uyumlu Otomatik Kapsül Rengi
    function getWeatherCodeColor(code) {
        if (!isCurrentDay) {
            if (code === 0 || code === 1 || code === 2) return "#1e1b4b";
            if (code === 3) return "#1e293b";
            if (code >= 45 && code <= 48) return "#334155";
            if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return "#0f172a";
            if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "#1e293b";
            if (code >= 95) return "#3b0764";
            return "#1e1b4b";
        }
        if (code === 0) return "#fde047";
        if (code === 1 || code === 2) return "#7dd3fc";
        if (code === 3) return "#94a3b8";
        if (code >= 45 && code <= 48) return "#cbd5e1";
        if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return "#38bdf8";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "#e0f2fe";
        if (code >= 95) return "#c084fc";
        return "#fde047";
    }

    function getCleanCityName() {
        var raw = Plasmoid.configuration.selectedLocationLabel || "Ankara";
        var parts = raw.split(",");
        if (parts.length > 2) return parts[parts.length - 1].trim();
        if (parts.length === 2) return parts[0].trim();
        return raw;
    }

    function getLocalizedDate() {
        var isEn = Plasmoid.configuration.language === "en";
        var daysTR = ["Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi"];
        var daysEN = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        var daysShortTR = ["Paz", "Pzt", "Sal", "Çar", "Per", "Cum", "Cts"];
        var daysShortEN = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];

        var monthsTR = ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"];
        var monthsEN = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        var monthsShortTR = ["Oca", "Şub", "Mar", "Nis", "May", "Haz", "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara"];
        var monthsShortEN = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

        var d = currentTime.getDay();
        var m = currentTime.getMonth();
        var dayNum = currentTime.getDate();
        var year = currentTime.getFullYear();
        var padDay = dayNum < 10 ? "0" + dayNum : dayNum;
        var padMonth = (m + 1) < 10 ? "0" + (m + 1) : (m + 1);

        var dayName = isEn ? daysEN[d] : daysTR[d];
        var dayShort = isEn ? daysShortEN[d] : daysShortTR[d];
        var monthName = isEn ? monthsEN[m] : monthsTR[m];
        var monthShort = isEn ? monthsShortEN[m] : monthsShortTR[m];

        switch(Plasmoid.configuration.dateFormat) {
            case 1: return dayNum + " " + monthName + " " + dayName;
            case 2: return padDay + "." + padMonth + "." + year;
            case 3: return dayNum + " " + monthShort + ", " + dayShort;
            case 4: return dayName + "\n" + dayNum + " " + monthName;
            case 0:
            default: return dayName + ", " + dayNum + " " + monthName;
        }
    }

    function mapToLocalSvgIcon(code, isDay) {
        var base = Qt.resolvedUrl("../icons/");
        var day = (isDay === undefined) ? true : Boolean(isDay);

        if (code === 0) return day ? (base + "weather-clear.svg") : getMoonPhaseIcon();
        if (code === 1 || code === 2) return day ? (base + "weather-few-clouds.svg") : (base + "weather-few-clouds-night.svg");
        if (code === 3) return base + "weather-overcast.svg";
        if (code >= 45 && code <= 48) return base + "weather-fog.svg";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return base + "weather-snow.svg";
        if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return base + "weather-showers.svg";
        if (code >= 95) return base + "weather-storm.svg";
        return day ? (base + "weather-few-clouds.svg") : (base + "weather-few-clouds-night.svg");
    }

    function getDayNameFromDateStr(dateStr) {
        if (!dateStr) return "";
        var parts = dateStr.split("-");
        var d = new Date(Date.UTC(parseInt(parts[0]), parseInt(parts[1]) - 1, parseInt(parts[2])));
        var daysTR = ["Paz", "Pzt", "Sal", "Çar", "Per", "Cum", "Cts"];
        var daysEN = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        return Plasmoid.configuration.language === "en" ? daysEN[d.getUTCDay()] : daysTR[d.getUTCDay()];
    }

    function fetchWeatherData() {
        var lat = Plasmoid.configuration.selectedLat;
        var lon = Plasmoid.configuration.selectedLon;
        if (lat === undefined || lon === undefined || isNaN(lat) || isNaN(lon)) return;

        if (activeWeatherXhr) {
            try { activeWeatherXhr.abort(); } catch (e) {}
            activeWeatherXhr = null;
        }

        var weatherUrl = "https://api.open-meteo.com/v1/forecast?latitude=" +
                         lat + "&longitude=" + lon + "&current=temperature_2m,relative_humidity_2m,wind_speed_10m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto";

        var wXhr = new XMLHttpRequest();
        activeWeatherXhr = wXhr;
        isFetchingWeather = true;
        weatherTimeoutTimer.restart();

        wXhr.open("GET", weatherUrl);
        wXhr.onreadystatechange = function() {
            if (wXhr.readyState !== XMLHttpRequest.DONE) return;
            if (activeWeatherXhr !== wXhr) return;

            weatherTimeoutTimer.stop();
            activeWeatherXhr = null;
            isFetchingWeather = false;

            if (wXhr.status === 200) {
                try {
                    var res = JSON.parse(wXhr.responseText);
                    if (res.current) {
                        isCurrentDay = (res.current.is_day === 1);
                        currentWeatherCode = res.current.weather_code;
                        currentTemp = Math.round(res.current.temperature_2m) + "°C";
                        weatherIconSource = mapToLocalSvgIcon(res.current.weather_code, isCurrentDay);
                        humidity = "%" + res.current.relative_humidity_2m;
                        windSpeed = Math.round(res.current.wind_speed_10m) + " km/h";
                        weatherLoaded = true;
                        weatherRetryStep = 0;
                        weatherRetryTimer.stop();
                    } else {
                        scheduleWeatherRetry();
                    }
                    if (res.daily && res.daily.time) {
                        var upcoming = [];
                        for (var i = 1; i < Math.min(4, res.daily.time.length); i++) {
                            upcoming.push({
                                day: getDayNameFromDateStr(res.daily.time[i]),
                                max: Math.round(res.daily.temperature_2m_max[i]) + "°C",
                                icon: mapToLocalSvgIcon(res.daily.weather_code[i], true)
                            });
                        }
                        dailyForecast = upcoming;
                    }
                    if (weatherLoaded && !releaseCheckDone) {
                        checkForReleaseUpdate();
                    }
                } catch (e) {
                    console.warn("kglassc: hava durumu verisi ayrıştırılamadı:", e);
                    scheduleWeatherRetry();
                }
            } else {
                // Ağ hazır değilse veya istek başarısızsa kısa aralıklarla tekrar dene
                scheduleWeatherRetry();
            }
        };
        wXhr.send();
    }

    Timer {
        id: weatherRetryTimer
        interval: 5000
        running: false
        repeat: false
        onTriggered: root.fetchWeatherData()
    }

    Timer {
        id: weatherTimeoutTimer
        interval: 12000
        running: false
        repeat: false
        onTriggered: {
            if (root.activeWeatherXhr) {
                var stale = root.activeWeatherXhr;
                root.activeWeatherXhr = null;
                root.isFetchingWeather = false;
                try { stale.abort(); } catch (e) {}
                root.scheduleWeatherRetry();
            }
        }
    }

    Component.onCompleted: {
        fetchWeatherData();
        checkForReleaseUpdate();
        refreshWallpaperPath();
    }

    Connections {
        target: Plasmoid.configuration
        function onSelectedLatChanged() {
            root.weatherRetryStep = 0;
            fetchWeatherData();
        }
        function onSelectedLonChanged() {
            root.weatherRetryStep = 0;
            fetchWeatherData();
        }
    }

    fullRepresentation: Item {
        anchors.fill: parent

        // Ana Kart Cam Efekti (kglasscontrol mimarisi: KGlassBlur.BlurHelper + GlassBackground + dış gölge + iç cam parıltısı)
        Item {
            id: glassContainer
            anchors.fill: parent
            visible: root.backgroundStyle !== 0

            // Çerçevesiz modlarda açık/koyu pencereler üzerinde kaybolmayı önleyen yumuşak dış gölge
            Repeater {
                model: root.cardShadowPad > 0 ? 5 : 0
                delegate: Rectangle {
                    required property int index
                    readonly property real spread: (index + 1) * 2
                    x: cardFrame.x - spread
                    y: cardFrame.y - spread + Math.min(3, index * 0.7)
                    width: cardFrame.width + spread * 2
                    height: cardFrame.height + spread * 2
                    radius: root.effectiveCardRadius + spread
                    color: "transparent"
                    border.width: 2.5
                    border.color: Qt.rgba(0, 0, 0, (root.isDarkTheme ? 0.22 : 0.095) * (1 - index / 5.2))
                }
            }

            Item {
                id: cardFrame
                anchors.fill: parent
                anchors.margins: root.cardShadowPad

                // kglasscontrol'den aktarılan kglassblur (KGlassBlur.BlurHelper) canlı KWin blur eklentisi
                property var nativeBlurItem: null
                Component.onCompleted: {
                    try {
                        nativeBlurItem = Qt.createQmlObject(
                            'import QtQuick\nimport "blur" as KGlassBlur\n' +
                            'KGlassBlur.BlurHelper {\n' +
                            '  anchors.fill: parent\n' +
                            '  blurEnabled: root.backgroundStyle !== 0 && (Plasmoid.configuration.blurEnabled !== undefined ? Plasmoid.configuration.blurEnabled : true)\n' +
                            '  radius: Math.round(root.effectiveCardRadius)\n' +
                            '  contrast: Plasmoid.configuration.blurContrast || 1.05\n' +
                            '  intensity: Plasmoid.configuration.blurIntensity || 1.0\n' +
                            '  saturation: Plasmoid.configuration.blurSaturation || 1.15\n' +
                            '}',
                            cardFrame, "kglassBlurItem");
                    } catch (e) {
                        nativeBlurItem = null;
                    }
                }

                Connections {
                    target: root
                    function onIsDarkThemeChanged() {
                        if (cardFrame.nativeBlurItem) cardFrame.nativeBlurItem.reapply();
                    }
                    function onThemeModeChanged() {
                        if (cardFrame.nativeBlurItem) cardFrame.nativeBlurItem.reapply();
                    }
                }

                // Masaüstü duvar kâğıdı buzlu cam katmanı (GlassBackground.qml)
                GlassBackground {
                    anchors.fill: parent
                    wallpaper: root.activeWallpaperPath
                    radius: root.effectiveCardRadius
                    blurAmount: Plasmoid.configuration.wallpaperBlurAmount !== undefined ? Plasmoid.configuration.wallpaperBlurAmount : 1.0
                    active: root.backgroundStyle !== 0 && (Plasmoid.configuration.blurEnabled !== undefined ? Plasmoid.configuration.blurEnabled : true)
                }

                Rectangle {
                    id: glassBase
                    anchors.fill: parent
                    radius: root.effectiveCardRadius
                    antialiasing: true

                    gradient: Gradient {
                        orientation: (Plasmoid.configuration.cardGradientAngle === 1) ? Gradient.Horizontal : Gradient.Vertical

                        GradientStop {
                            position: 0.0
                            color: Qt.rgba(root.effectiveCardColor.r, root.effectiveCardColor.g, root.effectiveCardColor.b, Plasmoid.configuration.cardOpacity)
                        }
                        GradientStop {
                            position: 1.0
                            color: {
                                if (Plasmoid.configuration.cardUseGradient) {
                                    return Qt.rgba(root.effectiveCardColor2.r, root.effectiveCardColor2.g, root.effectiveCardColor2.b, Plasmoid.configuration.cardOpacity);
                                }
                                return Qt.rgba(root.effectiveCardColor.r, root.effectiveCardColor.g, root.effectiveCardColor.b, Plasmoid.configuration.cardOpacity);
                            }
                        }
                    }

                    border.color: Qt.rgba(root.effectiveCardBorderColor.r, root.effectiveCardBorderColor.g, root.effectiveCardBorderColor.b, root.effectiveCardBorderAlpha)
                    border.width: Math.max(1.0, Plasmoid.configuration.cardBorderWidth)

                    // İnce iç cam parıltısı (kglasscontrol kart yüzeyi)
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        antialiasing: true
                        radius: Math.max(0, parent.radius - 1)
                        color: "transparent"
                        border.width: 1
                        border.color: root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.70)
                    }
                }
            }
        }

        // 12x8 Izgara Kılavuzu
        Grid {
            anchors.fill: parent
            anchors.margins: root.marginOffset
            columns: root.gridCols
            rows: root.gridRows
            visible: Plasmoid.configuration.editMode
            opacity: 0.25
            z: 1

            Repeater {
                model: root.gridCols * root.gridRows
                Rectangle {
                    width: root.cellWidth
                    height: root.cellHeight
                    color: "transparent"
                    border.color: "#3b82f6"
                    border.width: 0.5
                }
            }
        }

        // ==============================================================
        // TİTREMESİZ (GLITCH-FREE), SERBEST VE KALICI BLOK KAPSAYICISI
        // ==============================================================
        component GridBlockContainer: Item {
            id: blockContainer

            required property string blockPrefix
            required property bool isIsland
            required property bool enableShadow
            required property color capsuleColor
            required property real capsuleOpacity
            required property int capsuleRadius
            required property color activeTextColor

            property int liveCol: Plasmoid.configuration[blockPrefix + "Col"]
            property int liveRow: Plasmoid.configuration[blockPrefix + "Row"]
            property int liveSpanX: Plasmoid.configuration[blockPrefix + "SpanX"]
            property int liveSpanY: Plasmoid.configuration[blockPrefix + "SpanY"]

            x: root.marginOffset + liveCol * root.cellWidth
            y: root.marginOffset + liveRow * root.cellHeight
            width: liveSpanX * root.cellWidth
            height: liveSpanY * root.cellHeight
            clip: false

            Behavior on x { enabled: !Plasmoid.configuration.editMode; NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
            Behavior on y { enabled: !Plasmoid.configuration.editMode; NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
            Behavior on width { enabled: !Plasmoid.configuration.editMode; NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
            Behavior on height { enabled: !Plasmoid.configuration.editMode; NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }

            Rectangle {
                id: innerCapsule
                anchors.fill: parent
                anchors.margins: Math.max(2, Math.round(3 * root.uiScale))
                visible: blockContainer.isIsland
                radius: Math.min(blockContainer.capsuleRadius, Math.min(width, height) / 2)
                color: Qt.rgba(blockContainer.capsuleColor.r, blockContainer.capsuleColor.g, blockContainer.capsuleColor.b, blockContainer.capsuleOpacity)
                border.color: root.effectiveCapsuleBorder
                border.width: 1.2
            }

            MultiEffect {
                source: innerCapsule
                anchors.fill: innerCapsule
                visible: blockContainer.isIsland && blockContainer.enableShadow
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.18)
                shadowBlur: 0.5
                shadowVerticalOffset: 4
            }

            Rectangle {
                anchors.fill: parent
                visible: Plasmoid.configuration.editMode
                color: Qt.rgba(0.23, 0.51, 0.96, 0.08)
                border.color: "#3b82f6"
                border.width: 1.5
                radius: 6
                z: 10
            }

            MouseArea {
                anchors.fill: parent
                enabled: Plasmoid.configuration.editMode
                z: 20
                property real startRootX: 0
                property real startRootY: 0
                property int originCol: 0
                property int originRow: 0

                onPressed: function(mouse) {
                    var pt = mapToItem(root, mouse.x, mouse.y);
                    startRootX = pt.x;
                    startRootY = pt.y;
                    originCol = blockContainer.liveCol;
                    originRow = blockContainer.liveRow;
                    blockContainer.z = 50;
                }
                onPositionChanged: function(mouse) {
                    var pt = mapToItem(root, mouse.x, mouse.y);
                    var diffCol = Math.round((pt.x - startRootX) / root.cellWidth);
                    var diffRow = Math.round((pt.y - startRootY) / root.cellHeight);
                    var nextCol = originCol + diffCol;
                    var nextRow = originRow + diffRow;

                    if (blockContainer.liveCol !== nextCol) blockContainer.liveCol = nextCol;
                    if (blockContainer.liveRow !== nextRow) blockContainer.liveRow = nextRow;
                }
                onReleased: {
                    blockContainer.z = (blockPrefix === "weather" ? 15 : (blockPrefix === "clock" ? 5 : 8));
                    Plasmoid.configuration[blockPrefix + "Col"] = blockContainer.liveCol;
                    Plasmoid.configuration[blockPrefix + "Row"] = blockContainer.liveRow;
                }
            }

            Rectangle {
                visible: Plasmoid.configuration.editMode
                width: 18; height: 18; radius: 9
                color: "#3b82f6"; border.color: "#ffffff"; border.width: 2
                anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: -4
                z: 100

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.SizeFDiagCursor
                    preventStealing: true

                    property real startRootX: 0
                    property real startRootY: 0
                    property int startSpanX: 0
                    property int startSpanY: 0

                    onPressed: function(mouse) {
                        var pt = mapToItem(root, mouse.x, mouse.y);
                        startRootX = pt.x;
                        startRootY = pt.y;
                        startSpanX = blockContainer.liveSpanX;
                        startSpanY = blockContainer.liveSpanY;
                        blockContainer.z = 50;
                    }
                    onPositionChanged: function(mouse) {
                        var pt = mapToItem(root, mouse.x, mouse.y);
                        var addCols = Math.round((pt.x - startRootX) / root.cellWidth);
                        var addRows = Math.round((pt.y - startRootY) / root.cellHeight);

                        var nextSpanX = Math.max(1, startSpanX + addCols);
                        var nextSpanY = Math.max(1, startSpanY + addRows);

                        if (blockContainer.liveSpanX !== nextSpanX) blockContainer.liveSpanX = nextSpanX;
                        if (blockContainer.liveSpanY !== nextSpanY) blockContainer.liveSpanY = nextSpanY;
                    }
                    onReleased: {
                        blockContainer.z = (blockPrefix === "weather" ? 15 : (blockPrefix === "clock" ? 5 : 8));
                        Plasmoid.configuration[blockPrefix + "SpanX"] = blockContainer.liveSpanX;
                        Plasmoid.configuration[blockPrefix + "SpanY"] = blockContainer.liveSpanY;
                    }
                }
            }
        }

        // ==========================================
        // 1. BLOK: SAAT (Z: 5)
        // ==========================================
        GridBlockContainer {
            id: clockGridItem
            z: 5
            blockPrefix: "clock"
            isIsland: Plasmoid.configuration.clockIsland
            enableShadow: Plasmoid.configuration.clockShadow
            capsuleColor: root.isCustomTheme
                          ? Plasmoid.configuration.clockCapsuleColor
                          : (root.isDarkTheme ? "#1e293b" : "#e0f2fe")
            capsuleOpacity: Plasmoid.configuration.clockCapsuleOpacity
            capsuleRadius: Plasmoid.configuration.clockCapsuleRadius
            activeTextColor: root.isCustomTheme
                             ? Plasmoid.configuration.clockCustomTextColor
                             : (clockGridItem.isIsland
                                ? (root.isColorDark(clockGridItem.capsuleColor) ? "#f8fafc" : "#0f172a")
                                : root.effectiveTextColor)

            Item {
                anchors.fill: parent
                anchors.margins: Math.max(3, Math.round(6 * root.uiScale))
                clip: true

                Text {
                    anchors.fill: parent
                    visible: Plasmoid.configuration.clockStyle === 0
                    text: Qt.formatTime(root.currentTime, "hh:mm")
                    font.weight: Font.Light
                    font.family: Plasmoid.configuration.clockFontFamily
                    color: clockGridItem.activeTextColor
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font.pixelSize: Math.max(12, Math.min(parent.height * 0.75, parent.width * 0.38) * Plasmoid.configuration.clockFontScale)
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 10
                }

                Item {
                    id: analogDial
                    anchors.centerIn: parent
                    visible: Plasmoid.configuration.clockStyle === 1
                    readonly property real dialSize: Math.max(24, Math.min(parent.width, parent.height) * 0.92)
                    width: dialSize
                    height: dialSize

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.color: Qt.rgba(clockGridItem.activeTextColor.r, clockGridItem.activeTextColor.g, clockGridItem.activeTextColor.b, 0.25)
                        border.width: Math.max(1, analogDial.dialSize * 0.015)

                        Repeater {
                            model: 12
                            Item {
                                width: parent.width; height: parent.height
                                rotation: index * 30

                                Rectangle {
                                    anchors.top: parent.top; anchors.topMargin: Math.max(2, analogDial.dialSize * 0.03)
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.max(2, analogDial.dialSize * 0.025)
                                    height: width
                                    radius: width / 2
                                    color: clockGridItem.activeTextColor
                                    visible: (Plasmoid.configuration.analogStyle === 1) || (Plasmoid.configuration.analogStyle === 2 && index % 3 !== 0)
                                }
                                Rectangle {
                                    anchors.top: parent.top; anchors.topMargin: Math.max(1.5, analogDial.dialSize * 0.02)
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.max(1, analogDial.dialSize * 0.014)
                                    height: Math.max(3, analogDial.dialSize * 0.05)
                                    color: clockGridItem.activeTextColor
                                    visible: Plasmoid.configuration.analogStyle === 3
                                }
                                Text {
                                    anchors.top: parent.top
                                    anchors.topMargin: Plasmoid.configuration.analogStyle === 3 ? Math.max(5, analogDial.dialSize * 0.075) : Math.max(2, analogDial.dialSize * 0.025)
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: index === 0 ? "12" : index
                                    color: clockGridItem.activeTextColor
                                    font.pixelSize: Math.max(6, analogDial.dialSize * (Plasmoid.configuration.analogStyle === 3 ? 0.085 : 0.11))
                                    font.family: Plasmoid.configuration.clockFontFamily
                                    font.weight: Font.DemiBold
                                    rotation: -index * 30
                                    visible: analogDial.dialSize >= 56 && ((Plasmoid.configuration.analogStyle === 2 && index % 3 === 0) || (Plasmoid.configuration.analogStyle === 3))
                                }
                            }
                        }

                        Rectangle {
                            width: Math.max(2, analogDial.dialSize * 0.032)
                            height: parent.height * 0.28
                            radius: width / 2
                            color: clockGridItem.activeTextColor
                            x: parent.width / 2 - width / 2; y: parent.height / 2 - height
                            transformOrigin: Item.Bottom
                            rotation: (root.currentTime.getHours() % 12 + root.currentTime.getMinutes() / 60) * 30
                        }
                        Rectangle {
                            width: Math.max(1.5, analogDial.dialSize * 0.02)
                            height: parent.height * 0.38
                            radius: width / 2
                            color: clockGridItem.activeTextColor
                            x: parent.width / 2 - width / 2; y: parent.height / 2 - height
                            transformOrigin: Item.Bottom
                            rotation: root.currentTime.getMinutes() * 6
                        }
                        Rectangle {
                            width: Math.max(3.5, analogDial.dialSize * 0.045)
                            height: width
                            radius: width / 2
                            color: clockGridItem.activeTextColor
                            anchors.centerIn: parent
                        }
                    }
                }
            }
        }

        // ==========================================
        // 2. BLOK: TARİH (Z: 8)
        // ==========================================
        GridBlockContainer {
            id: dateGridItem
            z: 8
            blockPrefix: "date"
            isIsland: Plasmoid.configuration.dateIsland
            enableShadow: Plasmoid.configuration.dateShadow
            capsuleColor: root.isCustomTheme
                          ? Plasmoid.configuration.dateCapsuleColor
                          : (root.isDarkTheme ? "#1e293b" : "#ffffff")
            capsuleOpacity: Plasmoid.configuration.dateCapsuleOpacity
            capsuleRadius: Plasmoid.configuration.dateCapsuleRadius
            activeTextColor: root.isCustomTheme
                             ? Plasmoid.configuration.dateCustomTextColor
                             : (dateGridItem.isIsland
                                ? (root.isColorDark(dateGridItem.capsuleColor) ? "#f8fafc" : "#0f172a")
                                : root.effectiveTextColor)

            Item {
                anchors.fill: parent
                anchors.margins: Math.max(2, Math.round(4 * root.uiScale))
                clip: true

                Text {
                    anchors.fill: parent
                    text: root.getLocalizedDate()
                    font.weight: Font.DemiBold
                    font.family: Plasmoid.configuration.dateFontFamily
                    color: dateGridItem.activeTextColor
                    font.pixelSize: Math.max(10, Math.min(parent.height * 0.55, parent.width * 0.13) * Plasmoid.configuration.dateFontScale)
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 8
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                }
            }
        }

        // ==========================================
        // 3. BLOK: HAVA DURUMU (Z: 15)
        // ==========================================
        GridBlockContainer {
            id: weatherGridItem
            z: 15
            blockPrefix: "weather"
            // BAŞLANGIÇTA KAPSÜL KAPALI
            isIsland: (Plasmoid.configuration.weatherIsland !== undefined) ? Plasmoid.configuration.weatherIsland : false
            enableShadow: Plasmoid.configuration.weatherShadow

            capsuleColor: Plasmoid.configuration.weatherDynamicColor
                          ? root.getWeatherCodeColor(root.currentWeatherCode)
                          : (root.isCustomTheme
                             ? Plasmoid.configuration.weatherCapsuleColor
                             : (root.isDarkTheme ? "#1e293b" : "#fef3c7"))

            capsuleOpacity: Plasmoid.configuration.weatherCapsuleOpacity
            capsuleRadius: Plasmoid.configuration.weatherCapsuleRadius

            readonly property bool surfaceIsDark: weatherGridItem.isIsland
                                                  ? root.isColorDark(weatherGridItem.capsuleColor)
                                                  : root.isDarkTheme

            activeTextColor: {
                if (weatherGridItem.isIsland && (Plasmoid.configuration.weatherDynamicColor || !root.isCustomTheme)) {
                    return surfaceIsDark ? "#f8fafc" : "#0f172a";
                }
                return root.isCustomTheme ? Plasmoid.configuration.weatherCustomTextColor : root.effectiveTextColor;
            }

            readonly property color badgeSurfaceColor: surfaceIsDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)
            readonly property bool isWide: width > height * 1.35
            readonly property bool isCompact: width < 125 || height < 105
            readonly property bool showBadges: !isCompact && height > 112 && width >= 110
            readonly property bool showForecast: !isCompact && height > 142 && width >= 115
            readonly property bool isNightAutoSky: Plasmoid.configuration.weatherDynamicColor && !root.isCurrentDay && (root.currentWeatherCode <= 2)

            Item {
                anchors.fill: parent
                anchors.margins: weatherGridItem.isIsland ? Math.max(4, Math.min(16, weatherGridItem.capsuleRadius * 0.3)) : Math.max(3, Math.round(6 * root.uiScale))
                clip: true

                // ==============================================================
                // DİNAMİK ATMOSFER EFEKTLERİ (YILDIZ + YAĞMUR + KAR + GÜNEŞ + SİS)
                // ==============================================================
                Item {
                    anchors.fill: parent
                    z: 0
                    clip: true

                    // 1. GÜNEŞLİ / AÇIK HAVA EFEKTİ (Gündüz & Kod 0: Nefes Alan Işık Hale/Işınları)
                    Item {
                        id: sunnyLayer
                        anchors.fill: parent
                        readonly property bool isSunny: Plasmoid.configuration.weatherDynamicColor && root.isCurrentDay && (root.currentWeatherCode === 0)
                        visible: isSunny

                        // Merkezden yayılan sıcak altın rengi ışık halesi
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height) * 1.4
                            height: width
                            radius: width / 2
                            color: "transparent"
                            border.color: "#fef08a"
                            border.width: 1.5
                            opacity: 0.25

                            SequentialAnimation on scale {
                                loops: Animation.Infinite
                                running: sunnyLayer.isSunny
                                NumberAnimation { from: 0.85; to: 1.15; duration: 3200; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 1.15; to: 0.85; duration: 3200; easing.type: Easing.InOutSine }
                            }
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                running: sunnyLayer.isSunny
                                NumberAnimation { from: 0.15; to: 0.40; duration: 2500; easing.type: Easing.InOutQuad }
                                NumberAnimation { from: 0.40; to: 0.15; duration: 2500; easing.type: Easing.InOutQuad }
                            }
                        }

                        // Yavaşça dönen güneş ışık parçacıkları
                        Repeater {
                            model: 6
                            Rectangle {
                                property real angle: index * 60
                                width: 2.5; height: 2.5; radius: 1.25
                                color: "#fef08a"
                                opacity: 0.45
                                x: (parent.width / 2) + Math.cos(angle * Math.PI / 180) * (parent.height * 0.38)
                                y: (parent.height / 2) + Math.sin(angle * Math.PI / 180) * (parent.height * 0.38)

                                SequentialAnimation on opacity {
                                    loops: Animation.Infinite
                                    running: sunnyLayer.isSunny
                                    NumberAnimation { to: 0.1; duration: 1500 + index * 200 }
                                    NumberAnimation { to: 0.6; duration: 1500 + index * 200 }
                                }
                            }
                        }
                    }

                    // 2. SİSLİ / PUSLU HAVA EFEKTİ (Kod 45-48: Yatay Yavaş Süzülen Sis Dalgaları)
                    Item {
                        id: fogLayer
                        anchors.fill: parent
                        readonly property bool isFoggy: Plasmoid.configuration.weatherDynamicColor && (root.currentWeatherCode >= 45 && root.currentWeatherCode <= 48)
                        visible: isFoggy

                        Repeater {
                            model: [
                                { ry: 0.22, h: 10, d: 7000, maxOp: 0.28 },
                                { ry: 0.48, h: 14, d: 9500, maxOp: 0.35 },
                                { ry: 0.74, h: 12, d: 8200, maxOp: 0.25 }
                            ]
                            Rectangle {
                                y: modelData.ry * parent.height
                                width: parent.width * 1.6
                                height: modelData.h
                                radius: 8
                                color: Qt.rgba(1, 1, 1, modelData.maxOp)

                                NumberAnimation on x {
                                    loops: Animation.Infinite
                                    running: fogLayer.isFoggy
                                    from: -parent.width * 0.6
                                    to: parent.width * 0.1
                                    duration: modelData.d
                                }
                                SequentialAnimation on opacity {
                                    loops: Animation.Infinite
                                    running: fogLayer.isFoggy
                                    NumberAnimation { from: 0.1; to: modelData.maxOp; duration: modelData.d / 2; easing.type: Easing.InOutQuad }
                                    NumberAnimation { from: modelData.maxOp; to: 0.1; duration: modelData.d / 2; easing.type: Easing.InOutQuad }
                                }
                            }
                        }
                    }

                    // 3. Gece Açık Havada: Yıldızlar
                    Item {
                        anchors.fill: parent
                        visible: weatherGridItem.isNightAutoSky

                        Repeater {
                            model: [
                                { rx: 0.18, ry: 0.14, s: 2.0, op: 0.7 },
                                { rx: 0.82, ry: 0.18, s: 2.5, op: 0.9 },
                                { rx: 0.48, ry: 0.28, s: 1.5, op: 0.6 },
                                { rx: 0.12, ry: 0.52, s: 2.2, op: 0.8 },
                                { rx: 0.78, ry: 0.58, s: 1.8, op: 0.65 },
                                { rx: 0.32, ry: 0.72, s: 2.4, op: 0.85 },
                                { rx: 0.88, ry: 0.82, s: 1.5, op: 0.5 }
                            ]
                            Rectangle {
                                x: modelData.rx * parent.width
                                y: modelData.ry * parent.height
                                width: modelData.s; height: modelData.s
                                radius: modelData.s / 2
                                color: weatherGridItem.surfaceIsDark ? "#ffffff" : "#475569"
                                opacity: modelData.op

                                SequentialAnimation on opacity {
                                    loops: Animation.Infinite
                                    running: weatherGridItem.isNightAutoSky
                                    NumberAnimation { to: 0.2; duration: 1200 + index * 250; easing.type: Easing.InOutQuad }
                                    NumberAnimation { to: modelData.op; duration: 1200 + index * 250; easing.type: Easing.InOutQuad }
                                }
                            }
                        }
                    }

                    // 4. Yağmurlu Havada: Yağmur Damlaları
                    Item {
                        id: rainLayer
                        anchors.fill: parent
                        readonly property bool isRaining: Plasmoid.configuration.weatherDynamicColor && 
                                                          ((root.currentWeatherCode >= 51 && root.currentWeatherCode <= 67) || 
                                                           (root.currentWeatherCode >= 80 && root.currentWeatherCode <= 82) || 
                                                           root.currentWeatherCode >= 95)
                        visible: isRaining

                        Repeater {
                            model: 12
                            Rectangle {
                                x: (index * (parent.width / 11)) + (Math.random() * 8)
                                width: 1.5
                                height: 10 + (index % 4) * 3
                                radius: 0.75
                                color: weatherGridItem.surfaceIsDark ? "#bae6fd" : "#3b82f6"
                                opacity: 0.35 + (index % 3) * 0.15
                                rotation: 14

                                NumberAnimation on y {
                                    loops: Animation.Infinite
                                    running: rainLayer.isRaining
                                    from: -20
                                    to: rainLayer.height + 20
                                    duration: 650 + (index * 60)
                                }
                            }
                        }
                    }

                    // 5. Karlı Havada: Kar Taneleri
                    Item {
                        id: snowLayer
                        anchors.fill: parent
                        readonly property bool isSnowing: Plasmoid.configuration.weatherDynamicColor && 
                                                          ((root.currentWeatherCode >= 71 && root.currentWeatherCode <= 77) ||
                                                           root.currentWeatherCode === 85 || root.currentWeatherCode === 86)
                        visible: isSnowing

                        Repeater {
                            model: 10
                            Rectangle {
                                property real startX: (index * (parent.width / 9))
                                x: startX
                                width: 3 + (index % 3) * 1.5
                                height: width
                                radius: width / 2
                                color: weatherGridItem.surfaceIsDark ? "#ffffff" : "#94a3b8"
                                opacity: 0.5 + (index % 3) * 0.2

                                NumberAnimation on y {
                                    loops: Animation.Infinite
                                    running: snowLayer.isSnowing
                                    from: -15
                                    to: snowLayer.height + 15
                                    duration: 2400 + (index * 280)
                                }

                                SequentialAnimation on x {
                                    loops: Animation.Infinite
                                    running: snowLayer.isSnowing
                                    NumberAnimation { to: startX + 6; duration: 900 + (index * 150); easing.type: Easing.InOutSine }
                                    NumberAnimation { to: startX - 6; duration: 900 + (index * 150); easing.type: Easing.InOutSine }
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    enabled: !Plasmoid.configuration.editMode
                    z: 30
                    onClicked: {
                        if (!root.weatherLoaded) {
                            root.weatherRetryStep = 0;
                            root.fetchWeatherData();
                            return;
                        }
                        var lat = Number(Plasmoid.configuration.selectedLat);
                        var lon = Number(Plasmoid.configuration.selectedLon);
                        if (isNaN(lat) || isNaN(lon)) return;
                        var localePath = (Plasmoid.configuration.language === "en") ? "" : "tr-TR/";
                        var url = "https://weather.com/" + localePath + "weather/today/l/" + lat.toFixed(4) + "," + lon.toFixed(4);
                        Qt.openUrlExternally(url);
                    }
                }

                // DİKEY KART DÜZENİ
                ColumnLayout {
                    anchors.fill: parent
                    visible: !weatherGridItem.isWide
                    spacing: 4
                    z: 10

                    // Klasik Üst Dizilim (Küçük İkon, Ortalı)
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: Plasmoid.configuration.weatherLayoutType === 0
                        spacing: 2

                        Image {
                            source: root.weatherIconSource
                            sourceSize.width: 128; sourceSize.height: 128
                            fillMode: Image.PreserveAspectFit
                            Layout.preferredWidth: Math.min(48, weatherGridItem.width * 0.28, weatherGridItem.height * 0.24)
                            Layout.preferredHeight: Layout.preferredWidth
                            Layout.alignment: Qt.AlignHCenter
                        }

                        Text {
                            text: root.currentTemp
                            font.weight: Font.Bold
                            color: weatherGridItem.activeTextColor
                            font.family: Plasmoid.configuration.weatherFontFamily
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: Math.min(34, weatherGridItem.height * 0.22) * Plasmoid.configuration.weatherFontScale
                            fontSizeMode: Text.Fit
                            minimumPixelSize: 16
                        }

                        Text {
                            text: root.getCleanCityName()
                            font.pixelSize: Math.max(10, 12 * Plasmoid.configuration.weatherFontScale)
                            color: Qt.rgba(weatherGridItem.activeTextColor.r, weatherGridItem.activeTextColor.g, weatherGridItem.activeTextColor.b, 0.85)
                            font.family: Plasmoid.configuration.weatherFontFamily
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }
                    }

                    // Modern Üst Dizilim (Sol Üst Büyük İkon & Sağ Derece)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(54, weatherGridItem.height * 0.38)
                        visible: Plasmoid.configuration.weatherLayoutType !== 0
                        spacing: 6

                        Image {
                            source: root.weatherIconSource
                            sourceSize.width: 160; sourceSize.height: 160
                            fillMode: Image.PreserveAspectFit
                            Layout.preferredWidth: Math.min(weatherGridItem.width * 0.38, weatherGridItem.height * 0.35)
                            Layout.preferredHeight: Layout.preferredWidth
                            Layout.alignment: Qt.AlignVCenter
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 0

                            Text {
                                text: root.currentTemp
                                font.weight: Font.Bold
                                color: weatherGridItem.activeTextColor
                                font.family: Plasmoid.configuration.weatherFontFamily
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                font.pixelSize: Math.min(42, weatherGridItem.height * 0.28) * Plasmoid.configuration.weatherFontScale
                                fontSizeMode: Text.Fit
                                minimumPixelSize: 18
                            }
                            Text {
                                text: root.getCleanCityName()
                                font.pixelSize: Math.max(10, 12 * Plasmoid.configuration.weatherFontScale)
                                color: Qt.rgba(weatherGridItem.activeTextColor.r, weatherGridItem.activeTextColor.g, weatherGridItem.activeTextColor.b, 0.85)
                                font.family: Plasmoid.configuration.weatherFontFamily
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                            }
                        }
                    }

                    // Rozetler
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        visible: weatherGridItem.showBadges
                        spacing: Math.max(4, Math.round(6 * root.uiScale))

                        Rectangle {
                            radius: Math.max(6, Math.round(10 * root.uiScale))
                            color: weatherGridItem.badgeSurfaceColor
                            implicitWidth: nemRow.width + Math.max(8, Math.round(12 * root.uiScale))
                            implicitHeight: nemRow.height + Math.max(4, Math.round(6 * root.uiScale))
                            RowLayout {
                                id: nemRow
                                anchors.centerIn: parent
                                spacing: Math.max(3, Math.round(4 * root.uiScale))
                                Image {
                                    source: root.humidityIconSource
                                    sourceSize.width: 24; sourceSize.height: 24
                                    Layout.preferredWidth: Math.max(10, Math.min(18, Math.round(12 * root.uiScale)))
                                    Layout.preferredHeight: Layout.preferredWidth
                                }
                                Text {
                                    text: root.humidity
                                    font.pixelSize: Math.max(8, Math.min(15, 10 * root.uiScale * Plasmoid.configuration.weatherFontScale))
                                    font.weight: Font.Medium
                                    color: weatherGridItem.activeTextColor
                                    font.family: Plasmoid.configuration.weatherFontFamily
                                }
                            }
                        }

                        Rectangle {
                            radius: Math.max(6, Math.round(10 * root.uiScale))
                            color: weatherGridItem.badgeSurfaceColor
                            implicitWidth: ruzgarRow.width + Math.max(8, Math.round(12 * root.uiScale))
                            implicitHeight: ruzgarRow.height + Math.max(4, Math.round(6 * root.uiScale))
                            RowLayout {
                                id: ruzgarRow
                                anchors.centerIn: parent
                                spacing: Math.max(3, Math.round(4 * root.uiScale))
                                Image {
                                    source: root.windIconSource
                                    sourceSize.width: 24; sourceSize.height: 24
                                    Layout.preferredWidth: Math.max(10, Math.min(18, Math.round(12 * root.uiScale)))
                                    Layout.preferredHeight: Layout.preferredWidth
                                }
                                Text {
                                    text: root.windSpeed
                                    font.pixelSize: Math.max(8, Math.min(15, 10 * root.uiScale * Plasmoid.configuration.weatherFontScale))
                                    font.weight: Font.Medium
                                    color: weatherGridItem.activeTextColor
                                    font.family: Plasmoid.configuration.weatherFontFamily
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // 3 Günlük Tahminler
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        visible: weatherGridItem.showForecast
                        spacing: Math.max(3, Math.round(4 * root.uiScale))

                        Repeater {
                            model: root.dailyForecast
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.max(40, Math.min(72, weatherGridItem.height * 0.24))
                                Layout.minimumWidth: 28
                                radius: Math.max(6, Math.round(8 * root.uiScale))
                                color: weatherGridItem.badgeSurfaceColor

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: Math.max(1, Math.round(2 * root.uiScale))
                                    Text {
                                        text: modelData.day
                                        color: weatherGridItem.activeTextColor
                                        font.pixelSize: Math.max(8, Math.min(14, 10 * root.uiScale * Plasmoid.configuration.weatherFontScale))
                                        font.weight: Font.Medium
                                        font.family: Plasmoid.configuration.weatherFontFamily
                                        Layout.alignment: Qt.AlignHCenter
                                    }
                                    Image {
                                        source: modelData.icon
                                        sourceSize.width: 48; sourceSize.height: 48
                                        Layout.preferredWidth: Math.max(14, Math.min(28, Math.round(18 * root.uiScale)))
                                        Layout.preferredHeight: Layout.preferredWidth
                                        fillMode: Image.PreserveAspectFit
                                        Layout.alignment: Qt.AlignHCenter
                                    }
                                    Text {
                                        text: modelData.max
                                        color: weatherGridItem.activeTextColor
                                        font.pixelSize: Math.max(9, Math.min(15, 11 * root.uiScale * Plasmoid.configuration.weatherFontScale))
                                        font.weight: Font.Bold
                                        font.family: Plasmoid.configuration.weatherFontFamily
                                        Layout.alignment: Qt.AlignHCenter
                                    }
                                }
                            }
                        }
                    }
                }

                // YATAY KART DÜZENİ
                RowLayout {
                    anchors.fill: parent
                    visible: weatherGridItem.isWide
                    spacing: Math.max(6, Math.round(10 * root.uiScale))
                    z: 10

                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Math.max(5, Math.round(8 * root.uiScale))
                        Image {
                            source: root.weatherIconSource
                            sourceSize.width: 140; sourceSize.height: 140
                            Layout.preferredWidth: Math.max(24, Math.min(64, weatherGridItem.height * 0.58))
                            Layout.preferredHeight: Layout.preferredWidth
                        }
                        ColumnLayout {
                            spacing: -1
                            Text {
                                text: root.currentTemp
                                font.pixelSize: Math.max(14, Math.min(36, weatherGridItem.height * 0.40) * Plasmoid.configuration.weatherFontScale)
                                font.weight: Font.Bold
                                color: weatherGridItem.activeTextColor
                                font.family: Plasmoid.configuration.weatherFontFamily
                            }
                            Text {
                                text: root.getCleanCityName()
                                font.pixelSize: Math.max(9, Math.min(16, 11 * root.uiScale * Plasmoid.configuration.weatherFontScale))
                                color: Qt.rgba(weatherGridItem.activeTextColor.r, weatherGridItem.activeTextColor.g, weatherGridItem.activeTextColor.b, 0.82)
                                font.family: Plasmoid.configuration.weatherFontFamily
                                elide: Text.ElideRight
                            }
                        }
                    }

                    ColumnLayout {
                        visible: weatherGridItem.width > 190
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Math.max(2, Math.round(3 * root.uiScale))
                        RowLayout {
                            spacing: 4
                            Image {
                                source: root.humidityIconSource
                                Layout.preferredWidth: Math.max(10, Math.min(16, Math.round(12 * root.uiScale)))
                                Layout.preferredHeight: Layout.preferredWidth
                            }
                            Text {
                                text: root.humidity
                                font.pixelSize: Math.max(8, Math.min(14, 10 * root.uiScale * Plasmoid.configuration.weatherFontScale))
                                color: weatherGridItem.activeTextColor
                                font.family: Plasmoid.configuration.weatherFontFamily
                            }
                        }
                        RowLayout {
                            spacing: 4
                            Image {
                                source: root.windIconSource
                                Layout.preferredWidth: Math.max(10, Math.min(16, Math.round(12 * root.uiScale)))
                                Layout.preferredHeight: Layout.preferredWidth
                            }
                            Text {
                                text: root.windSpeed
                                font.pixelSize: Math.max(8, Math.min(14, 10 * root.uiScale * Plasmoid.configuration.weatherFontScale))
                                color: weatherGridItem.activeTextColor
                                font.family: Plasmoid.configuration.weatherFontFamily
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        visible: weatherGridItem.width > 255
                        spacing: Math.max(3, Math.round(4 * root.uiScale))

                        Repeater {
                            model: root.dailyForecast
                            Rectangle {
                                Layout.preferredWidth: Math.max(32, Math.min(54, Math.round(38 * root.uiScale)))
                                Layout.preferredHeight: Math.max(38, Math.min(62, weatherGridItem.height * 0.72))
                                radius: Math.max(6, Math.round(8 * root.uiScale))
                                color: weatherGridItem.badgeSurfaceColor
                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 1
                                    Text {
                                        text: modelData.day
                                        color: weatherGridItem.activeTextColor
                                        font.pixelSize: Math.max(7, Math.min(12, 8.5 * root.uiScale * Plasmoid.configuration.weatherFontScale))
                                        font.family: Plasmoid.configuration.weatherFontFamily
                                        Layout.alignment: Qt.AlignHCenter
                                    }
                                    Image {
                                        source: modelData.icon
                                        Layout.preferredWidth: Math.max(12, Math.min(22, Math.round(14 * root.uiScale)))
                                        Layout.preferredHeight: Layout.preferredWidth
                                        Layout.alignment: Qt.AlignHCenter
                                    }
                                    Text {
                                        text: modelData.max
                                        color: weatherGridItem.activeTextColor
                                        font.pixelSize: Math.max(8, Math.min(13, 9.5 * root.uiScale * Plasmoid.configuration.weatherFontScale))
                                        font.weight: Font.Bold
                                        font.family: Plasmoid.configuration.weatherFontFamily
                                        Layout.alignment: Qt.AlignHCenter
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Yeni sürüm bildirimi (yalnızca güncelleme mevcutsa küçük tıklanabilir rozet)
        Rectangle {
            visible: root.updateAvailable && Plasmoid.configuration.autoCheckUpdates
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Math.max(6, root.marginOffset * 0.6)
            z: 60
            height: 20
            width: updateBadgeText.implicitWidth + 14
            radius: 10
            color: root.isDarkTheme ? Qt.rgba(0.23, 0.51, 0.96, 0.85) : Qt.rgba(0.15, 0.39, 0.92, 0.90)

            Text {
                id: updateBadgeText
                anchors.centerIn: parent
                text: "↑ " + root.latestReleaseTag
                color: "#ffffff"
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (updaterObj.latestRelease && !updaterObj.installing) {
                        updaterObj.installRelease(updaterObj.latestRelease);
                    } else {
                        Qt.openUrlExternally("https://github.com/" + (Plasmoid.configuration.updateRepo || "SIRIUS-B1T3/kglassc") + "/releases/latest");
                    }
                }
            }
        }

        Timer {
            interval: 1000
            running: true
            repeat: true
            onTriggered: root.currentTime = new Date()
        }

        Timer {
            interval: (Plasmoid.configuration.updateInterval || 15) * 60 * 1000
            running: true
            repeat: true
            onTriggered: fetchWeatherData()
        }
    }
}