#!/usr/bin/env python3
"""
kglassc Central Configuration Manager

Maintains a persistent XDG configuration file (~/.config/kglassc/config.json)
that survives plasmoid upgrades, reinstalls, and rollbacks without resetting
user preferences back to defaults.
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import re
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any

PLUGIN_ID = "org.kwin6.camkart"
SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parent
XDG_CONFIG_HOME = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
CENTRAL_DIR = XDG_CONFIG_HOME / "kglassc"
CENTRAL_CONFIG = CENTRAL_DIR / "config.json"
BACKUP_DIR = CENTRAL_DIR / "backups"
APPLETSRC_PATH = XDG_CONFIG_HOME / "plasma-org.kde.plasma.desktop-appletsrc"
INSTALLED_PLASMOID_DIR = Path.home() / ".local/share/plasma/plasmoids" / PLUGIN_ID


def find_main_xml() -> Path:
    candidates = [
        REPO_ROOT / "contents/config/main.xml",
        INSTALLED_PLASMOID_DIR / "contents/config/main.xml",
    ]
    for path in candidates:
        if path.is_file():
            return path
    raise FileNotFoundError("contents/config/main.xml bulunamadı.")


def parse_typed_value(raw: str, kcfg_type: str) -> Any:
    val = raw.strip()
    t = kcfg_type.lower()
    if t == "bool":
        return val.lower() in ("true", "1", "yes", "on")
    if t == "int":
        return int(float(val))
    if t == "double":
        return float(val)
    return val


def format_kconfig_value(val: Any) -> str:
    if isinstance(val, bool):
        return "true" if val else "false"
    return str(val)


def load_schema_defaults(xml_path: Path | None = None) -> tuple[dict[str, dict[str, Any]], dict[str, dict[str, str]]]:
    path = xml_path or find_main_xml()
    tree = ET.parse(path)
    root = tree.getroot()
    ns = ""
    if root.tag.startswith("{"):
        ns = root.tag.split("}")[0] + "}"

    defaults: dict[str, dict[str, Any]] = {}
    types: dict[str, dict[str, str]] = {}

    for group_el in root.findall(f"{ns}group"):
        group_name = group_el.attrib.get("name", "General")
        defaults.setdefault(group_name, {})
        types.setdefault(group_name, {})
        for entry_el in group_el.findall(f"{ns}entry"):
            key = entry_el.attrib["name"]
            ktype = entry_el.attrib.get("type", "String")
            default_el = entry_el.find(f"{ns}default")
            raw_default = (default_el.text or "") if default_el is not None else ""
            defaults[group_name][key] = parse_typed_value(raw_default, ktype)
            types[group_name][key] = ktype

    return defaults, types


def load_central_config() -> dict[str, Any]:
    if not CENTRAL_CONFIG.is_file():
        return {}
    with CENTRAL_CONFIG.open("r", encoding="utf-8") as f:
        return json.load(f)


def save_central_config(data: dict[str, Any], create_backup: bool = True) -> None:
    CENTRAL_DIR.mkdir(parents=True, exist_ok=True)
    if create_backup and CENTRAL_CONFIG.is_file():
        BACKUP_DIR.mkdir(parents=True, exist_ok=True)
        ts = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
        shutil.copy2(CENTRAL_CONFIG, BACKUP_DIR / f"config-{ts}.json")
    data["updatedAt"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
    with CENTRAL_CONFIG.open("w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")


def init_or_migrate() -> dict[str, Any]:
    """Create central config or merge newly added defaults without overwriting existing settings."""
    defaults, _ = load_schema_defaults()
    existing = load_central_config()
    groups = existing.get("settings", {}) if isinstance(existing.get("settings"), dict) else {}

    merged: dict[str, dict[str, Any]] = {}
    for group, entries in defaults.items():
        merged[group] = {}
        existing_group = groups.get(group, {}) if isinstance(groups.get(group), dict) else {}
        for key, default_val in entries.items():
            if key in existing_group:
                merged[group][key] = existing_group[key]
            else:
                merged[group][key] = default_val

    payload = {
        "schemaVersion": 1,
        "pluginId": PLUGIN_ID,
        "settings": merged,
    }
    save_central_config(payload, create_backup=CENTRAL_CONFIG.is_file())
    return payload


def parse_appletsrc_sections(lines: list[str]) -> list[tuple[str | None, list[str]]]:
    """Line-preserving parser for KConfig INI files."""
    sections: list[tuple[str | None, list[str]]] = []
    current_header: str | None = None
    current_lines: list[str] = []

    for line in lines:
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            sections.append((current_header, current_lines))
            current_header = stripped
            current_lines = [line]
        else:
            current_lines.append(line)
    sections.append((current_header, current_lines))
    return sections


def find_kglassc_prefixes(sections: list[tuple[str | None, list[str]]]) -> list[str]:
    """Find all [Containments][X][Applets][Y] headers whose plugin=org.kwin6.camkart."""
    prefixes: list[str] = []
    applet_re = re.compile(r"^(\[Containments\]\[\d+\]\[Applets\]\[\d+\])$")
    for header, body in sections:
        if not header or not applet_re.match(header):
            continue
        for line in body[1:]:
            if line.strip() == f"plugin={PLUGIN_ID}":
                prefixes.append(header)
                break
    return prefixes


def export_from_plasma(appletsrc: Path = APPLETSRC_PATH) -> dict[str, Any]:
    """Export org.kwin6.camkart settings from Plasma appletsrc into central config."""
    payload = init_or_migrate()
    if not appletsrc.is_file():
        print(f"Bilgi: {appletsrc} bulunamadı; merkezi config varsayılanlarla hazırlandı: {CENTRAL_CONFIG}")
        return payload

    _, types = load_schema_defaults()
    lines = appletsrc.read_text(encoding="utf-8", errors="replace").splitlines(keepends=True)
    sections = parse_appletsrc_sections(lines)
    prefixes = find_kglassc_prefixes(sections)

    if not prefixes:
        print(f"Bilgi: {appletsrc} içinde aktif '{PLUGIN_ID}' örneği bulunamadı; mevcut merkezi config korundu.")
        return payload

    # Use the last matching instance (most recently added/active)
    target_prefix = prefixes[-1]
    settings = payload["settings"]
    exported_count = 0

    for header, body in sections:
        if not header or not header.startswith(f"{target_prefix}[Configuration]["):
            continue
        m = re.match(re.escape(target_prefix) + r"\[Configuration\]\[([^\]]+)\]$", header)
        if not m:
            continue
        group = m.group(1)
        if group not in settings:
            continue
        for line in body[1:]:
            if "=" not in line or line.lstrip().startswith("#"):
                continue
            k, v = line.split("=", 1)
            key = k.strip()
            if key in types.get(group, {}):
                try:
                    settings[group][key] = parse_typed_value(v, types[group][key])
                    exported_count += 1
                except ValueError:
                    pass

    save_central_config(payload, create_backup=True)
    print(f"OK -> {exported_count} ayar Plasma'dan merkezi config'e aktarıldı: {CENTRAL_CONFIG}")
    return payload


def import_to_plasma(appletsrc: Path = APPLETSRC_PATH) -> None:
    """Restore central config settings into all org.kwin6.camkart sections in Plasma appletsrc."""
    if not CENTRAL_CONFIG.is_file():
        print(f"Bilgi: Merkezi config henüz yok ({CENTRAL_CONFIG}); önce oluşturuluyor.")
        init_or_migrate()

    payload = load_central_config()
    settings: dict[str, dict[str, Any]] = payload.get("settings", {})
    if not appletsrc.is_file():
        print(f"Bilgi: {appletsrc} bulunamadı; Plasma henüz yapılandırma yazmamış.")
        return

    lines = appletsrc.read_text(encoding="utf-8", errors="replace").splitlines(keepends=True)
    sections = parse_appletsrc_sections(lines)
    prefixes = find_kglassc_prefixes(sections)

    if not prefixes:
        print(f"Bilgi: {appletsrc} içinde '{PLUGIN_ID}' örneği bulunamadı; değişiklik yapılmadı.")
        return

    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    ts = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    shutil.copy2(appletsrc, BACKUP_DIR / f"appletsrc-{ts}.bak")

    # Track which (prefix, group) sections already exist
    existing_headers = {h for h, _ in sections if h}
    updated_sections: list[tuple[str | None, list[str]]] = []

    for header, body in sections:
        matched_group = None
        if header:
            for prefix in prefixes:
                m = re.match(re.escape(prefix) + r"\[Configuration\]\[([^\]]+)\]$", header)
                if m and m.group(1) in settings:
                    matched_group = m.group(1)
                    break

        if not matched_group:
            updated_sections.append((header, body))
            continue

        group_values = settings[matched_group]
        seen_keys: set[str] = set()
        new_body = [body[0]]
        trailing_blanks: list[str] = []

        # Separate trailing blank lines so new keys stay inside the section
        content_lines = body[1:]
        while content_lines and content_lines[-1].strip() == "":
            trailing_blanks.insert(0, content_lines.pop())

        for line in content_lines:
            if "=" in line and not line.lstrip().startswith("#"):
                k, _ = line.split("=", 1)
                key = k.strip()
                if key in group_values:
                    new_body.append(f"{key}={format_kconfig_value(group_values[key])}\n")
                    seen_keys.add(key)
                    continue
            new_body.append(line)

        for key, val in group_values.items():
            if key not in seen_keys:
                new_body.append(f"{key}={format_kconfig_value(val)}\n")

        new_body.extend(trailing_blanks)
        updated_sections.append((header, new_body))

    # Append missing [Configuration][Group] sections for each prefix
    for prefix in prefixes:
        for group, group_values in settings.items():
            sec_header = f"{prefix}[Configuration][{group}]"
            if sec_header not in existing_headers and group_values:
                new_lines = ["\n", f"{sec_header}\n"]
                for key, val in group_values.items():
                    new_lines.append(f"{key}={format_kconfig_value(val)}\n")
                updated_sections.append((sec_header, new_lines))

    output = "".join("".join(body) for _, body in updated_sections)
    appletsrc.write_text(output, encoding="utf-8")
    print(f"OK -> Merkezi config {len(prefixes)} '{PLUGIN_ID}' örneğine uygulandı: {appletsrc}")


def set_key(group: str, key: str, raw_value: str) -> None:
    defaults, types = load_schema_defaults()
    if group not in types or key not in types[group]:
        print(f"HATA: Bilinmeyen ayar: {group}.{key}", file=sys.stderr)
        sys.exit(1)
    payload = init_or_migrate()
    payload["settings"][group][key] = parse_typed_value(raw_value, types[group][key])
    save_central_config(payload, create_backup=True)
    print(f"OK -> {group}.{key} = {payload['settings'][group][key]!r} ({CENTRAL_CONFIG})")


def main() -> None:
    parser = argparse.ArgumentParser(description="kglassc Merkezi Ayar Yöneticisi")
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("init", help="Merkezi config oluştur veya yeni varsayılanları birleştir")
    sub.add_parser("export", help="Plasma ayarlarını ~/.config/kglassc/config.json dosyasına aktar")
    sub.add_parser("import", help="~/.config/kglassc/config.json ayarlarını Plasma'ya geri yükle")
    sub.add_parser("show", help="Merkezi config içeriğini yazdır")
    sub.add_parser("reset", help="Merkezi config'i yedekleyip varsayılanlara sıfırla")

    p_set = sub.add_parser("set", help="Tek bir ayarı güncelle")
    p_set.add_argument("group", help="Ayar grubu (General, Clock, Date, Weather)")
    p_set.add_argument("key", help="Ayar anahtarı")
    p_set.add_argument("value", help="Yeni değer")

    args = parser.parse_args()

    if args.cmd == "init":
        init_or_migrate()
        print(f"OK -> Merkezi config hazır: {CENTRAL_CONFIG}")
    elif args.cmd == "export":
        export_from_plasma()
    elif args.cmd == "import":
        import_to_plasma()
    elif args.cmd == "show":
        if not CENTRAL_CONFIG.is_file():
            init_or_migrate()
        print(CENTRAL_CONFIG.read_text(encoding="utf-8"))
    elif args.cmd == "reset":
        defaults, _ = load_schema_defaults()
        save_central_config({"schemaVersion": 1, "pluginId": PLUGIN_ID, "settings": defaults}, create_backup=True)
        print(f"OK -> Merkezi config varsayılanlara sıfırlandı (eski dosya yedeklendi): {CENTRAL_CONFIG}")
    elif args.cmd == "set":
        set_key(args.group, args.key, args.value)


if __name__ == "__main__":
    main()
