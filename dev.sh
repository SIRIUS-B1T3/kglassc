#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

PLUGIN_ID="$(python3 -c "import json; print(json.load(open('metadata.json'))['KPlugin']['Id'])" 2>/dev/null || echo "org.kwin6.camkart")"
PLASMOID_DIR="$HOME/.local/share/plasma/plasmoids/$PLUGIN_ID"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

print_help() {
    cat <<EOF
kglassc yerel geliştirme ve kontrol aracı

Kullanım: ./dev.sh [komut]

Komutlar:
  preview   (varsayılan) Önce doğrulama/lint çalıştırır, ardından plasmoidviewer ile açar
  check        Yalnızca metadata.json, main.xml ve QML (qmllint) kontrollerini çalıştırır
  build-plugin C++ KF6::WindowSystem KWin blur eklentisini derler
  watch        Dosyaları izler; her kayıtta otomatik lint yapıp plasmoidviewer'ı yeniler
  package      Eklentiyi derler ve sürümlü .plasmoid paketi oluşturur (kglassc-vX.Y.Z.plasmoid)
  link      Projeyi ~/.local/share/plasma/plasmoids/$PLUGIN_ID dizinine sembolik bağlar
  reload    Gerçek Plasma masaüstünü (plasmashell) yeniler
  update    scripts/updater.sh üzerinden son GitHub release'ine günceller
  rollback  scripts/updater.sh üzerinden bir önceki sürüme geri döner
  config    scripts/config-manager.py komutlarını çalıştırır (init|export|import|show|set|reset)
  help      Bu yardım mesajını gösterir
EOF
}

run_checks() {
    echo -e "${CYAN}==> 1/3 metadata.json kontrol ediliyor...${NC}"
    python3 -c "
import json, sys
data = json.load(open('metadata.json', encoding='utf-8'))
assert 'KPlugin' in data and 'Id' in data['KPlugin'], 'KPlugin.Id eksik'
print('    OK -> Plugin ID:', data['KPlugin']['Id'])
"

    echo -e "${CYAN}==> 2/3 contents/config/main.xml kontrol ediliyor...${NC}"
    python3 -c "
import xml.etree.ElementTree as ET
ET.parse('contents/config/main.xml')
print('    OK -> XML gecerli')
"

    echo -e "${CYAN}==> 3/3 qmllint çalıştırılıyor...${NC}"
    if command -v qmllint >/dev/null 2>&1; then
        qmllint -I /usr/lib/qt6/qml contents/ui/*.qml contents/config/config.qml
        echo -e "    ${GREEN}OK -> QML hatası bulunmadı${NC}"
    else
        echo -e "    ${YELLOW}UYARI -> qmllint bulunamadı, atlanıyor${NC}"
    fi
}

run_preview() {
    run_checks
    if ! command -v plasmoidviewer >/dev/null 2>&1; then
        echo -e "${RED}HATA: plasmoidviewer bulunamadı. 'plasma-sdk' paketini kurun.${NC}" >&2
        exit 1
    fi
    echo -e "${GREEN}==> plasmoidviewer başlatılıyor...${NC}"
    exec plasmoidviewer -a "$ROOT_DIR"
}

compute_checksum() {
    find "$ROOT_DIR/contents" "$ROOT_DIR/metadata.json" -type f -printf '%T@ %p\n' 2>/dev/null | sort | sha256sum | awk '{print $1}'
}

run_watch() {
    if ! command -v plasmoidviewer >/dev/null 2>&1; then
        echo -e "${RED}HATA: plasmoidviewer bulunamadı. 'plasma-sdk' paketini kurun.${NC}" >&2
        exit 1
    fi

    VIEWER_PID=""
    cleanup() {
        if [[ -n "$VIEWER_PID" ]] && kill -0 "$VIEWER_PID" 2>/dev/null; then
            kill "$VIEWER_PID" 2>/dev/null || true
        fi
        exit 0
    }
    trap cleanup INT TERM

    start_viewer() {
        if [[ -n "$VIEWER_PID" ]] && kill -0 "$VIEWER_PID" 2>/dev/null; then
            kill "$VIEWER_PID" 2>/dev/null || true
            wait "$VIEWER_PID" 2>/dev/null || true
        fi
        if run_checks; then
            echo -e "${GREEN}==> plasmoidviewer yeniden başlatılıyor...${NC}"
            plasmoidviewer -a "$ROOT_DIR" &
            VIEWER_PID=$!
        else
            echo -e "${RED}==> Hata nedeniyle önizleme başlatılmadı, düzeltme bekleniyor...${NC}"
        fi
    }

    echo -e "${CYAN}==> İzleme modu aktif (çıkmak için Ctrl+C)...${NC}"
    LAST_HASH="$(compute_checksum)"
    start_viewer

    while true; do
        sleep 1
        CUR_HASH="$(compute_checksum)"
        if [[ "$CUR_HASH" != "$LAST_HASH" ]]; then
            LAST_HASH="$CUR_HASH"
            echo -e "\n${YELLOW}==> Değişiklik algılandı! Yenileniyor...${NC}"
            start_viewer
        fi
    done
}

run_link() {
    mkdir -p "$(dirname "$PLASMOID_DIR")"
    if [[ -L "$PLASMOID_DIR" ]]; then
        ln -sfn "$ROOT_DIR" "$PLASMOID_DIR"
        echo -e "${GREEN}OK -> Sembolik bağ güncellendi: $PLASMOID_DIR -> $ROOT_DIR${NC}"
    elif [[ -e "$PLASMOID_DIR" ]]; then
        echo -e "${RED}HATA: $PLASMOID_DIR zaten bir dizin/dosya olarak mevcut. Önce yedekleyip kaldırın.${NC}" >&2
        exit 1
    else
        ln -s "$ROOT_DIR" "$PLASMOID_DIR"
        echo -e "${GREEN}OK -> Sembolik bağ oluşturuldu: $PLASMOID_DIR -> $ROOT_DIR${NC}"
    fi
}

run_reload() {
    echo -e "${CYAN}==> Plasma masaüstü yenileniyor...${NC}"
    if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
        systemctl --user restart plasma-plasmashell.service
        echo -e "${GREEN}OK -> plasma-plasmashell.service yeniden başlatıldı${NC}"
    else
        nohup plasmashell --replace >/dev/null 2>&1 &
        echo -e "${GREEN}OK -> plasmashell --replace tetiklendi${NC}"
    fi
}

run_build_plugin() {
    if [[ ! -f "$ROOT_DIR/plugin/CMakeLists.txt" ]]; then
        return 0
    fi
    if ! command -v cmake >/dev/null 2>&1; then
        echo -e "${YELLOW}UYARI: cmake bulunamadı; C++ KWin blur eklentisi derlenemedi.${NC}"
        return 0
    fi
    echo -e "${CYAN}==> C++ KF6::WindowSystem KWin blur eklentisi derleniyor...${NC}"
    if command -v ninja >/dev/null 2>&1; then
        cmake -B "$ROOT_DIR/plugin/build" -S "$ROOT_DIR/plugin" -G Ninja >/dev/null
    else
        cmake -B "$ROOT_DIR/plugin/build" -S "$ROOT_DIR/plugin" >/dev/null
    fi
    cmake --build "$ROOT_DIR/plugin/build"
    echo -e "${GREEN}OK -> contents/ui/kglasscblur/libkglasscblurplugin.so hazır${NC}"
}

run_package() {
    run_build_plugin
    run_checks
    local ver
    ver="$(python3 -c "import json; print(json.load(open('metadata.json'))['KPlugin']['Version'])")"
    local out="kglassc-v${ver}.plasmoid"
    rm -f "$out"
    zip -r "$out" metadata.json contents LICENSE README.md >/dev/null
    echo -e "${GREEN}OK -> Paket oluşturuldu: $out${NC}"
}

CMD="${1:-preview}"
shift || true
case "$CMD" in
    preview) run_preview ;;
    check|lint) run_checks ;;
    build-plugin) run_build_plugin ;;
    watch) run_watch ;;
    package) run_package ;;
    link) run_link ;;
    reload) run_reload ;;
    update) exec "$ROOT_DIR/scripts/updater.sh" update "$@" ;;
    rollback) exec "$ROOT_DIR/scripts/updater.sh" rollback "$@" ;;
    config) exec python3 "$ROOT_DIR/scripts/config-manager.py" "$@" ;;
    help|-h|--help) print_help ;;
    *)
        echo -e "${RED}Bilinmeyen komut: $CMD${NC}" >&2
        print_help
        exit 1
        ;;
esac
