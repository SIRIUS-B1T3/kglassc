#!/usr/bin/env bash
set -euo pipefail

GITHUB_REPO="${KGLASSC_REPO:-SIRIUS-B1T3/kglassc}"
PLUGIN_ID="org.kwin6.camkart"
PLASMOID_DIR="$HOME/.local/share/plasma/plasmoids/$PLUGIN_ID"

echo "==> Installing kglassc ($PLUGIN_ID) from $GITHUB_REPO..."

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# Try latest GitHub Release first; fall back to main branch archive
read -r DL_URL DL_KIND < <(python3 - "$GITHUB_REPO" <<'PY'
import json, sys, urllib.request

repo = sys.argv[1]
api = f"https://api.github.com/repos/{repo}/releases/latest"
req = urllib.request.Request(api, headers={
    "Accept": "application/vnd.github+json",
    "User-Agent": "kglassc-installer",
})
try:
    with urllib.request.urlopen(req, timeout=15) as r:
        data = json.loads(r.read().decode("utf-8"))
        for a in data.get("assets", []):
            if a.get("name", "").endswith(".plasmoid"):
                print(a["browser_download_url"], "plasmoid")
                sys.exit(0)
        if data.get("tarball_url"):
            print(data["tarball_url"], "tarball")
            sys.exit(0)
except Exception:
    pass

print(f"https://github.com/{repo}/archive/refs/heads/main.tar.gz", "tarball")
PY
)

echo "==> Downloading ($DL_KIND): $DL_URL"
python3 - "$DL_URL" "$TMP_DIR/pkg.$DL_KIND" <<'PY'
import sys, urllib.request
req = urllib.request.Request(sys.argv[1], headers={"User-Agent": "kglassc-installer"})
with urllib.request.urlopen(req, timeout=30) as r, open(sys.argv[2], "wb") as f:
    f.write(r.read())
PY

SRC_PATH="$TMP_DIR/pkg.$DL_KIND"
if [[ "$DL_KIND" == "tarball" ]]; then
    mkdir -p "$TMP_DIR/src"
    tar -xzf "$SRC_PATH" -C "$TMP_DIR/src" --strip-components=1
    SRC_PATH="$TMP_DIR/src"
fi

# Preserve existing central config if available
CONFIG_MGR=""
if [[ -f "$SRC_PATH/scripts/config-manager.py" ]]; then
    CONFIG_MGR="$SRC_PATH/scripts/config-manager.py"
fi
if [[ -n "$CONFIG_MGR" ]]; then
    python3 "$CONFIG_MGR" export || true
fi

# Replace dev symlink if present
if [[ -L "$PLASMOID_DIR" ]]; then
    rm -f "$PLASMOID_DIR"
fi

if command -v kpackagetool6 >/dev/null 2>&1; then
    if [[ -d "$PLASMOID_DIR" ]]; then
        kpackagetool6 --type Plasma/Applet --upgrade "$SRC_PATH"
    else
        kpackagetool6 --type Plasma/Applet --install "$SRC_PATH"
    fi
else
    mkdir -p "$(dirname "$PLASMOID_DIR")"
    rm -rf "$PLASMOID_DIR"
    if [[ -d "$SRC_PATH" ]]; then
        cp -a "$SRC_PATH" "$PLASMOID_DIR"
    else
        mkdir -p "$PLASMOID_DIR"
        unzip -q "$SRC_PATH" -d "$PLASMOID_DIR"
    fi
fi

if [[ -n "$CONFIG_MGR" ]]; then
    python3 "$CONFIG_MGR" init || true
    python3 "$CONFIG_MGR" import || true
fi

echo "==> kglassc installed successfully! Add 'Cam Saat ve Hava Kartı' from KDE Add Widgets."
