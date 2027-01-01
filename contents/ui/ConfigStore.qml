import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Tüm kullanıcı ayarlarını ~/.config/kglassc/config.json dosyasında merkezi olarak saklar.
// Eklenti güncellendiğinde, eski sürüme dönüldüğünde veya kaldırılıp yeniden eklendiğinde ayarlar korunur.
Item {
    id: store
    visible: false

    property var cfg: null
    property bool loaded: false
    property bool hydrating: false
    property int _cmdSeq: 0

    readonly property string configDir: "$HOME/.config/kglassc"
    readonly property string configPath: "$HOME/.config/kglassc/config.json"

    readonly property var keys: [
        "editMode", "language", "themeMode",
        "autoCheckUpdates", "autoInstallUpdates", "createBackup", "updateRepo", "dismissedVersion",
        "cardRadius", "cardOpacity", "cardColor", "cardBorderColor", "cardBorderWidth", "cardShadow",
        "cardUseGradient", "cardColor2", "cardGradientAngle",
        "clockStyle", "analogStyle", "clockFontFamily", "clockFontScale",
        "clockIsland", "clockShadow", "clockCapsuleColor", "clockCapsuleOpacity", "clockCapsuleRadius", "clockCustomTextColor",
        "clockCol", "clockRow", "clockSpanX", "clockSpanY",
        "dateFormat", "dateFontFamily", "dateFontScale",
        "dateIsland", "dateShadow", "dateCapsuleColor", "dateCapsuleOpacity", "dateCapsuleRadius", "dateCustomTextColor",
        "dateCol", "dateRow", "dateSpanX", "dateSpanY",
        "weatherLayoutType", "weatherDynamicColor", "weatherFontFamily", "weatherFontScale",
        "weatherIsland", "weatherShadow", "weatherCapsuleColor", "weatherCapsuleOpacity", "weatherCapsuleRadius", "weatherCustomTextColor",
        "weatherCol", "weatherRow", "weatherSpanX", "weatherSpanY",
        "selectedLocationLabel", "selectedLat", "selectedLon", "updateInterval",
        "backgroundStyle", "blurEnabled", "blurContrast", "blurIntensity", "blurSaturation", "wallpaperBlurAmount"
    ]

    function shq(s) { return "'" + String(s || "").replace(/'/g, "'\\''") + "'"; }

    property var callbacks: ({})
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            exec.disconnectSource(sourceName);
            var cb = store.callbacks[sourceName];
            if (cb) {
                delete store.callbacks[sourceName];
                cb(data["stdout"] || "", data["exit code"] || 0);
            }
        }
    }

    function run(cmd, cb) {
        _cmdSeq += 1;
        var uniqueCmd = cmd + " #kglassc_cfg_" + _cmdSeq;
        if (cb) callbacks[uniqueCmd] = cb;
        exec.connectSource(uniqueCmd);
    }

    function loadGlobal() {
        if (!cfg) return;
        run("cat \"" + configPath + "\" 2>/dev/null || true", function(out) {
            var trimmed = (out || "").trim();
            if (trimmed !== "") {
                try {
                    var parsed = JSON.parse(trimmed);
                    // Hem düz JSON hem de scripts/config-manager.py'nin { settings: { Group: {...} } } formatını destekle
                    var flat = {};
                    if (parsed && typeof parsed === "object") {
                        if (parsed.settings && typeof parsed.settings === "object") {
                            for (var grp in parsed.settings) {
                                var gObj = parsed.settings[grp];
                                if (gObj && typeof gObj === "object") {
                                    for (var gk in gObj) flat[gk] = gObj[gk];
                                }
                            }
                        }
                        for (var pk in parsed) {
                            if (pk !== "settings" && pk !== "schemaVersion" && pk !== "pluginId" && pk !== "updatedAt") {
                                flat[pk] = parsed[pk];
                            }
                        }
                        hydrating = true;
                        for (var i = 0; i < keys.length; i++) {
                            var k = keys[i];
                            if (Object.prototype.hasOwnProperty.call(flat, k) && flat[k] !== undefined && cfg[k] !== flat[k]) {
                                try { cfg[k] = flat[k]; } catch (e) {}
                            }
                        }
                        hydrating = false;
                        loaded = true;
                        return;
                    }
                } catch (e) {
                    hydrating = false;
                }
            }
            loaded = true;
            saveNow();
        });
    }

    function snapshot() {
        var obj = {};
        if (!cfg) return obj;
        for (var i = 0; i < keys.length; i++) {
            var k = keys[i];
            try {
                if (cfg[k] !== undefined) obj[k] = cfg[k];
            } catch (e) {}
        }
        return obj;
    }

    function saveNow() {
        if (!cfg || hydrating || !loaded) return;
        var jsonStr = JSON.stringify(snapshot(), null, 2) + "\n";
        var cmd = "mkdir -p \"" + configDir + "\" && printf '%s' " + shq(jsonStr)
                + " > \"" + configDir + "/.config.json.tmp\" && "
                + "mv -f \"" + configDir + "/.config.json.tmp\" \"" + configPath + "\"";
        run(cmd);
    }

    function scheduleSave() {
        if (!loaded || hydrating) return;
        saveTimer.restart();
    }

    Timer {
        id: saveTimer
        interval: 350
        repeat: false
        onTriggered: store.saveNow()
    }

    Connections {
        target: store.cfg
        ignoreUnknownSignals: true
        function onValueChanged() { store.scheduleSave(); }
    }

    Component.onCompleted: Qt.callLater(loadGlobal)
}
