#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_MGR="$SCRIPT_DIR/config-manager.py"

GITHUB_REPO="${KGLASSC_REPO:-SIRIUS-B1T3/kglassc}"
PLUGIN_ID="org.kwin6.camkart"
PLASMOID_DIR="$HOME/.local/share/plasma/plasmoids/$PLUGIN_ID"
STATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/kglassc"
BACKUPS_DIR="$STATE_DIR/backups"
HISTORY_FILE="$STATE_DIR/history.json"
SYSTEMD_USER_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

print_help() {
    cat <<EOF
kglassc Release Güncelleme & Geri Alma (Rollback) Yöneticisi

Kullanım: ./scripts/updater.sh <komut> [seçenekler]

Komutlar:
  check                   GitHub Releases üzerinden yeni sürüm kontrolü yapar
  update [vX.Y.Z]         Son (veya belirtilen) release'e günceller; mevcut sürümü yedekler ve merkezi ayarları korur
  rollback [yedek-adı]    Bir önceki (veya seçilen) yedek sürüme geri döner ve merkezi ayarları korur
  list-backups            Geri dönülebilecek tüm sürüm yedeklerini listeler
  enable-auto             systemd --user zamanlayıcısı ile günlük otomatik güncellemeyi etkinleştirir
  disable-auto            Otomatik güncelleme zamanlayıcısını kaldırır
  status                  Kurulu sürüm, yedek sayısı, merkezi config ve zamanlayıcı durumunu gösterir
  help                    Bu yardım mesajını gösterir

Seçenekler:
  --no-reload             Güncelleme/geri alma sonrası plasmashell'i yeniden başlatma
EOF
}

get_installed_version() {
    local meta=""
    if [[ -f "$PLASMOID_DIR/metadata.json" ]]; then
        meta="$PLASMOID_DIR/metadata.json"
    elif [[ -f "$REPO_ROOT/metadata.json" ]]; then
        meta="$REPO_ROOT/metadata.json"
    fi
    if [[ -n "$meta" ]]; then
        python3 -c "import json,sys; print(json.load(open(sys.argv[1], encoding='utf-8'))['KPlugin'].get('Version','0.0.0'))" "$meta"
    else
        echo "0.0.0"
    fi
}

reload_plasma() {
    if [[ "${NO_RELOAD:-0}" == "1" ]]; then
        echo -e "${YELLOW}==> --no-reload belirtildi; plasmashell yeniden başlatılmadı.${NC}"
        return
    fi
    echo -e "${CYAN}==> Plasma masaüstü yenileniyor...${NC}"
    if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
        systemctl --user restart plasma-plasmashell.service
        echo -e "${GREEN}OK -> plasma-plasmashell.service yenilendi${NC}"
    elif command -v plasmashell >/dev/null 2>&1; then
        nohup plasmashell --replace >/dev/null 2>&1 &
        echo -e "${GREEN}OK -> plasmashell --replace tetiklendi${NC}"
    fi
}

fetch_release_json() {
    local tag="${1:-}"
    local api_url="https://api.github.com/repos/$GITHUB_REPO/releases/latest"
    if [[ -n "$tag" ]]; then
        api_url="https://api.github.com/repos/$GITHUB_REPO/releases/tags/$tag"
    fi
    python3 - "$api_url" <<'PY'
import sys, urllib.request, urllib.error, json

url = sys.argv[1]
req = urllib.request.Request(url, headers={
    "Accept": "application/vnd.github+json",
    "User-Agent": "kglassc-updater"
})
try:
    with urllib.request.urlopen(req, timeout=15) as resp:
        data = json.loads(resp.read().decode("utf-8"))
        print(json.dumps(data))
except urllib.error.HTTPError as e:
    print(f"HTTP_ERROR:{e.code}", file=sys.stderr)
    sys.exit(1)
except Exception as e:
    print(f"NET_ERROR:{e}", file=sys.stderr)
    sys.exit(1)
PY
}

compare_versions() {
    python3 - "$1" "$2" <<'PY'
import sys
def parse(v):
    return [int(x) if x.isdigit() else 0 for x in v.lstrip("vV").split(".")]
a, b = parse(sys.argv[1]), parse(sys.argv[2])
n = max(len(a), len(b))
a += [0] * (n - len(a))
b += [0] * (n - len(b))
print(1 if a > b else (-1 if a < b else 0))
PY
}

backup_current_installation() {
    local cur_ver="$1"
    mkdir -p "$BACKUPS_DIR"
    local ts
    ts="$(date +%Y%m%d-%H%M%S)"
    local backup_name="v${cur_ver}-${ts}"
    local backup_path="$BACKUPS_DIR/$backup_name"

    if [[ -e "$PLASMOID_DIR" ]]; then
        cp -rL "$PLASMOID_DIR" "$backup_path"
    elif [[ -f "$REPO_ROOT/metadata.json" ]]; then
        mkdir -p "$backup_path"
        cp -a "$REPO_ROOT/metadata.json" "$REPO_ROOT/contents" "$backup_path/"
        [[ -f "$REPO_ROOT/LICENSE" ]] && cp -a "$REPO_ROOT/LICENSE" "$backup_path/"
        [[ -f "$REPO_ROOT/README.md" ]] && cp -a "$REPO_ROOT/README.md" "$backup_path/"
    else
        echo ""
        return
    fi

    python3 - "$HISTORY_FILE" "$backup_name" "$cur_ver" "$backup_path" <<'PY'
import json, sys, datetime
from pathlib import Path

hist_path = Path(sys.argv[1])
entry = {
    "name": sys.argv[2],
    "version": sys.argv[3],
    "path": sys.argv[4],
    "createdAt": datetime.datetime.now(datetime.timezone.utc).isoformat(),
}
data = []
if hist_path.is_file():
    try:
        data = json.loads(hist_path.read_text(encoding="utf-8"))
    except Exception:
        data = []
data.append(entry)
hist_path.parent.mkdir(parents=True, exist_ok=True)
hist_path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
PY
    echo "$backup_name"
}

install_from_archive_or_dir() {
    local src="$1"
    # If currently symlinked (dev mode), replace symlink with real install dir safely
    if [[ -L "$PLASMOID_DIR" ]]; then
        rm -f "$PLASMOID_DIR"
    fi

    if command -v kpackagetool6 >/dev/null 2>&1; then
        if [[ -d "$PLASMOID_DIR" ]]; then
            kpackagetool6 --type Plasma/Applet --upgrade "$src"
        else
            kpackagetool6 --type Plasma/Applet --install "$src"
        fi
    else
        mkdir -p "$(dirname "$PLASMOID_DIR")"
        rm -rf "$PLASMOID_DIR"
        if [[ -d "$src" ]]; then
            cp -a "$src" "$PLASMOID_DIR"
        else
            mkdir -p "$PLASMOID_DIR"
            unzip -q "$src" -d "$PLASMOID_DIR"
        fi
    fi
}

cmd_check() {
    local cur_ver
    cur_ver="$(get_installed_version)"
    echo -e "${CYAN}==> Kurulu sürüm: v${cur_ver}${NC}"
    echo -e "${CYAN}==> GitHub Releases kontrol ediliyor ($GITHUB_REPO)...${NC}"

    local rel_json
    if ! rel_json="$(fetch_release_json)"; then
        echo -e "${YELLOW}UYARI: Yayınlanmış bir GitHub Release bulunamadı veya ağ erişimi yok.${NC}"
        return 1
    fi

    local latest_tag
    latest_tag="$(python3 -c "import json,sys; print(json.loads(sys.argv[1]).get('tag_name',''))" "$rel_json")"
    local cmp
    cmp="$(compare_versions "$latest_tag" "$cur_ver")"

    if [[ "$cmp" == "1" ]]; then
        echo -e "${GREEN}Yeni sürüm mevcut: ${latest_tag} (kurulu: v${cur_ver})${NC}"
        echo -e "Güncellemek için: ./scripts/updater.sh update"
    else
        echo -e "${GREEN}Güncelsiniz (kurulu: v${cur_ver}, son release: ${latest_tag}).${NC}"
    fi
}

cmd_update() {
    local target_tag="${1:-}"
    local cur_ver
    cur_ver="$(get_installed_version)"

    echo -e "${CYAN}==> 1/5 Merkezi ayarlar yedekleniyor...${NC}"
    python3 "$CONFIG_MGR" export

    echo -e "${CYAN}==> 2/5 Release bilgisi alınıyor ($GITHUB_REPO ${target_tag:-latest})...${NC}"
    local rel_json
    if ! rel_json="$(fetch_release_json "$target_tag")"; then
        echo -e "${RED}HATA: GitHub Release bilgisi alınamadı.${NC}" >&2
        exit 1
    fi

    local latest_tag download_url asset_type
    read -r latest_tag download_url asset_type < <(python3 - "$rel_json" <<'PY'
import json, sys
data = json.loads(sys.argv[1])
tag = data.get("tag_name", "")
url = ""
atype = "tarball"
for a in data.get("assets", []):
    if a.get("name", "").endswith(".plasmoid"):
        url = a.get("browser_download_url", "")
        atype = "plasmoid"
        break
if not url:
    url = data.get("tarball_url", "")
print(tag, url, atype)
PY
)

    if [[ -z "$target_tag" ]]; then
        local cmp
        cmp="$(compare_versions "$latest_tag" "$cur_ver")"
        if [[ "$cmp" != "1" ]]; then
            echo -e "${GREEN}Zaten güncel sürümdesiniz (v${cur_ver} >= ${latest_tag}).${NC}"
            return 0
        fi
    fi

    echo -e "${CYAN}==> 3/5 Mevcut sürüm (v${cur_ver}) geri alma için yedekleniyor...${NC}"
    local backup_name
    backup_name="$(backup_current_installation "$cur_ver")"
    [[ -n "$backup_name" ]] && echo -e "    Yedek oluşturuldu: $backup_name"

    echo -e "${CYAN}==> 4/5 ${latest_tag} indiriliyor ve kuruluyor...${NC}"
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "$tmp_dir"' RETURN

    local dl_file="$tmp_dir/release.${asset_type}"
    python3 - "$download_url" "$dl_file" <<'PY'
import sys, urllib.request
req = urllib.request.Request(sys.argv[1], headers={"User-Agent": "kglassc-updater"})
with urllib.request.urlopen(req, timeout=30) as r, open(sys.argv[2], "wb") as f:
    f.write(r.read())
PY

    if [[ "$asset_type" == "plasmoid" ]]; then
        install_from_archive_or_dir "$dl_file"
    else
        mkdir -p "$tmp_dir/extracted"
        tar -xzf "$dl_file" -C "$tmp_dir/extracted" --strip-components=1
        install_from_archive_or_dir "$tmp_dir/extracted"
    fi

    echo -e "${CYAN}==> 5/5 Merkezi ayarlar korunarak geri yükleniyor...${NC}"
    python3 "$CONFIG_MGR" init
    python3 "$CONFIG_MGR" import

    echo -e "${GREEN}OK -> kglassc ${latest_tag} sürümüne güncellendi (geri almak için: ./scripts/updater.sh rollback).${NC}"
    reload_plasma
}

cmd_list_backups() {
    if [[ ! -d "$BACKUPS_DIR" ]] || [[ -z "$(ls -A "$BACKUPS_DIR" 2>/dev/null)" ]]; then
        echo "Henüz kaydedilmiş bir sürüm yedeği yok."
        return 0
    fi
    echo -e "${CYAN}Kayıtlı geri alma (rollback) yedekleri:${NC}"
    ls -1t "$BACKUPS_DIR" | nl -w2 -s'. '
}

cmd_rollback() {
    local target="${1:-}"
    if [[ ! -d "$BACKUPS_DIR" ]] || [[ -z "$(ls -A "$BACKUPS_DIR" 2>/dev/null)" ]]; then
        echo -e "${RED}HATA: Geri dönülecek yedek bulunamadı ($BACKUPS_DIR).${NC}" >&2
        exit 1
    fi

    if [[ -z "$target" ]]; then
        target="$(ls -1t "$BACKUPS_DIR" | head -n 1)"
    fi

    local target_path="$BACKUPS_DIR/$target"
    if [[ ! -d "$target_path" ]]; then
        echo -e "${RED}HATA: Yedek bulunamadı: $target${NC}" >&2
        cmd_list_backups
        exit 1
    fi

    echo -e "${CYAN}==> 1/3 Mevcut ayarlar merkezi config'e aktarılıyor...${NC}"
    python3 "$CONFIG_MGR" export

    echo -e "${CYAN}==> 2/3 '$target' sürümüne geri dönülüyor...${NC}"
    install_from_archive_or_dir "$target_path"

    echo -e "${CYAN}==> 3/3 Merkezi ayarlar geri yükleniyor...${NC}"
    python3 "$CONFIG_MGR" import

    echo -e "${GREEN}OK -> '$target' sürümüne başarıyla geri dönüldü.${NC}"
    reload_plasma
}

cmd_enable_auto() {
    mkdir -p "$SYSTEMD_USER_DIR"
    cat > "$SYSTEMD_USER_DIR/kglassc-updater.service" <<EOF
[Unit]
Description=kglassc Plasma Widget Automatic Release Updater
After=network-online.target

[Service]
Type=oneshot
ExecStart=$SCRIPT_DIR/updater.sh update
EOF

    cat > "$SYSTEMD_USER_DIR/kglassc-updater.timer" <<EOF
[Unit]
Description=Daily check for kglassc GitHub Releases

[Timer]
OnCalendar=daily
RandomizedDelaySec=15m
Persistent=true

[Install]
WantedBy=timers.target
EOF

    systemctl --user daemon-reload
    systemctl --user enable --now kglassc-updater.timer
    echo -e "${GREEN}OK -> Otomatik güncelleme zamanlayıcısı etkinleştirildi (günlük).${NC}"
}

cmd_disable_auto() {
    systemctl --user disable --now kglassc-updater.timer 2>/dev/null || true
    rm -f "$SYSTEMD_USER_DIR/kglassc-updater.timer" "$SYSTEMD_USER_DIR/kglassc-updater.service"
    systemctl --user daemon-reload 2>/dev/null || true
    echo -e "${GREEN}OK -> Otomatik güncelleme zamanlayıcısı devre dışı bırakıldı.${NC}"
}

cmd_status() {
    echo -e "${CYAN}=== kglassc Durumu ===${NC}"
    echo "Kurulu sürüm    : v$(get_installed_version)"
    echo "Plasmoid yolu   : $PLASMOID_DIR"
    echo "Merkezi config  : ${XDG_CONFIG_HOME:-$HOME/.config}/kglassc/config.json"
    local bcount=0
    if [[ -d "$BACKUPS_DIR" ]]; then
        bcount="$(ls -1 "$BACKUPS_DIR" 2>/dev/null | wc -l)"
    fi
    echo "Yedek sayısı    : $bcount ($BACKUPS_DIR)"
    if systemctl --user is-enabled kglassc-updater.timer >/dev/null 2>&1; then
        echo -e "Oto-güncelleme  : ${GREEN}Etkin (systemd user timer)${NC}"
    else
        echo -e "Oto-güncelleme  : ${YELLOW}Kapalı${NC}"
    fi
}

# Parse optional --no-reload flag
NO_RELOAD=0
ARGS=()
for arg in "$@"; do
    if [[ "$arg" == "--no-reload" ]]; then
        NO_RELOAD=1
    else
        ARGS+=("$arg")
    fi
done

CMD="${ARGS[0]:-help}"
ARG1="${ARGS[1]:-}"

case "$CMD" in
    check) cmd_check ;;
    update) cmd_update "$ARG1" ;;
    rollback) cmd_rollback "$ARG1" ;;
    list-backups) cmd_list_backups ;;
    enable-auto) cmd_enable_auto ;;
    disable-auto) cmd_disable_auto ;;
    status) cmd_status ;;
    help|-h|--help) print_help ;;
    *)
        echo -e "${RED}Bilinmeyen komut: $CMD${NC}" >&2
        print_help
        exit 1
        ;;
esac
