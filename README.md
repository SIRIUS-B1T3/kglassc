# kglassc

<p align="center">
  <strong>A customizable, theme-adaptive glassmorphism Clock, Date &amp; Weather plasmoid for KDE Plasma 6.</strong>
</p>

<p align="center">
  <a href="https://kde.org/plasma-desktop/">
    <img src="https://img.shields.io/badge/KDE%20Plasma-6-3daee9?style=for-the-badge&logo=kde&logoColor=white" alt="KDE Plasma 6">
  </a>
  <a href="https://doc.qt.io/qt-6/qmlapplications.html">
    <img src="https://img.shields.io/badge/Qt-6-41cd52?style=for-the-badge&logo=qt&logoColor=white" alt="Qt 6">
  </a>
  <a href="https://doc.qt.io/qt-6/qtqml-index.html">
    <img src="https://img.shields.io/badge/Language-QML-6c9?style=for-the-badge" alt="QML">
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-GPL--3.0-blue?style=for-the-badge" alt="GPL-3.0 License">
  </a>
  <a href="https://github.com/SIRIUS-B1T3/kglassc/releases">
    <img src="https://img.shields.io/github/v/release/SIRIUS-B1T3/kglassc?style=for-the-badge&color=orange" alt="Latest Release">
  </a>
  <a href="https://github.com/SIRIUS-B1T3/kglassc/issues">
    <img src="https://img.shields.io/github/issues/SIRIUS-B1T3/kglassc?style=for-the-badge" alt="Open Issues">
  </a>
</p>

<p align="center">
  <a href="https://github.com/SIRIUS-B1T3/kglassc/stargazers">Star the project</a>
  ·
  <a href="https://github.com/SIRIUS-B1T3/kglassc/issues">Report a bug</a>
  ·
  <a href="https://github.com/SIRIUS-B1T3/kglassc/releases">Releases</a>
  ·
  <a href="CHANGELOG.md">Changelog</a>
</p>

---

## Overview

**kglassc** (*KDE Glass Clock*, plugin ID: `org.kwin6.camkart`) is a KDE Plasma 6 desktop widget that combines a digital/analog clock, localized date, and live weather card inside a translucent glassmorphism surface.

It automatically adapts to **KDE Plasma Light and Dark themes**, scales its layout and typography **responsively to any widget size**, stores preferences in a **central configuration file (`~/.config/kglassc/config.json`)** so settings never reset on updates, and includes a **release-based automatic updater with one-command rollback**.

---

## Features

### Adaptive Light / Dark Theming
- **4 Theme Modes** (`General & Card → Theme Mode`):
  - **Auto (System Theme)** *(default)*: Detects Plasma's active theme luminance via `Kirigami.Theme.backgroundColor` and switches card surface, borders, shadows, capsule backgrounds, subtle badges, atmospheric particles, and text colors automatically between Light and Dark palettes.
  - **Light Theme** / **Dark Theme**: Forces a harmonious glass light or dark palette regardless of system theme.
  - **Custom (Manual Colors)**: Unlocks full manual control over card color, 2-color gradient, border color, capsule colors, and per-block text colors.
- Automatic contrast calculation keeps text readable over dynamic day/night weather capsules.

### Responsive Card Layout & Free-Form 12×8 Grid
- **Responsive Scaling**: Margins, corner radii, digital/analog clock proportions (dial ticks, hands, numbers), date typography, weather icons, humidity/wind badges, and 3-day forecast tiles scale smoothly with the card's actual width and height.
- **Smart Breakpoints**: Automatically switches the weather block between compact, vertical, and wide horizontal layouts as you resize the widget.
- **Edit Mode (`editMode`)**: Drag and resize the Clock, Date, and Weather blocks freely on a 12×8 guide grid — including beyond the card edges into surrounding empty space — with persistent coordinates.
- **Per-Block Capsule / Mini Island**: Give any block its own rounded glass capsule with independent opacity, corner radius, shadow, and color.

### Clock, Date & Weather
- **Clock Block**: Modern digital (`HH:MM`) or analog clock with 4 dial styles (*Minimal*, *Dotted*, *Dotted + 12/3/6/9*, *Ticks + Numbers*).
- **Date Block**: Localized **Turkish (`tr`)** and **English (`en`)** dates in 5 formats.
- **Weather Block**:
  - Live temperature, humidity, wind speed, and **3-day forecast** powered by [Open-Meteo](https://open-meteo.com/) (no API key required) with built-in city/district search.
  - **Classic** (centered icon) and **Modern** (side-by-side large icon & temperature) layouts.
  - Real-time **synodic moon phase** icons on clear nights.
  - Dynamic day/night capsule colors and animated atmospheric effects (sun halo/rays, drifting fog, twinkling stars, rain, snow).
  - Clicking the weather card opens the localized Weather.com forecast page for the selected coordinates (or retries immediately if offline).
  - **Offline Recovery & Manual Refresh**: Automatically retries with exponential backoff (`5s → 10s → 15s → 25s → 45s → 60s`) and a 12-second request timeout when booting without internet, plus a right-click **Refresh Weather** context menu action.

### Central Configuration & Release Auto-Updater with Rollback
- **Central Persistent Config (`~/.config/kglassc/config.json`)**: Live in-widget [`ConfigStore.qml`](contents/ui/ConfigStore.qml) + CLI [`scripts/config-manager.py`](scripts/config-manager.py). Automatically saves and restores all settings across upgrades, reinstalls, rollbacks, and widget re-additions.
- **In-Widget Update & Rollback Manager (`System & Updates` Tab)**: Ported from `kglassappstarter` (`Updater.qml` + `configSystem.qml`) with:
  - GitHub Releases list with automatic **Atom XML + `curl` fallback** (immune to GitHub API 403 rate limits).
  - One-click **Update**, **Reinstall**, or **Downgrade** to any published release, plus optional **automatic background installation** (`autoInstallUpdates`).
  - Automatic **local version backups** (`~/.local/share/kglassc/backups/`, keeps last 3 versions) with total size display, **Open Folder**, **Restore**, **Delete**, and **Delete All** controls.
  - Automatic Plasma restart with desktop notifications (`notify-send` / `gdbus`) before and after reload.
- **Live Glass Blur & KWin Controls (`Blur & Effects` Tab)**:
  - Bundled `kglassblur` (`KGlassBlur.BlurHelper`) C++ QML plugin with `updatePolish()` frame sync, `1px` anti-aliasing inset, and zero closing-animation flicker.
  - Live desktop wallpaper frosted glass (`GlassBackground.qml`) that tracks global widget position in real time as you move or resize the widget.
  - Direct **KWin Blur Strength (`1–15`)**, **KWin Noise Strength (`0–14`)**, contrast, intensity, saturation, and desktop wallpaper blur sliders.

---

## Project Structure

```text
kglassc/
├── metadata.json                 # Plasma 6 applet metadata (Id: org.kwin6.camkart)
├── install.sh                    # One-command installer (latest release or main fallback)
├── dev.sh                        # Local lint, preview, watch, build-plugin, package, symlink & reload helper
├── CHANGELOG.md                  # Release history
├── kglassblur/                   # C++ KF6::WindowSystem KWin blur plugin (KGlassBlur.BlurHelper)
├── scripts/
│   ├── config-manager.py         # Central ~/.config/kglassc/config.json CLI sync & migration tool
│   └── updater.sh                # CLI GitHub Release updater, systemd timer & rollback tool
├── contents/
│   ├── config/
│   │   ├── config.qml            # Configuration dialog categories (6 tabs)
│   │   └── main.xml              # KConfigXT configuration schema
│   ├── icons/                    # Custom SVG icons (weather, wind, humidity, moon phases)
│   └── ui/
│       ├── main.qml              # Main plasmoid UI, adaptive theme, responsive grid & APIs
│       ├── GlassBackground.qml   # Live position-tracking desktop wallpaper frosted glass layer
│       ├── ConfigStore.qml       # Live ~/.config/kglassc/config.json persistence store
│       ├── Updater.qml           # In-widget GitHub Releases updater, backup & rollback engine
│       ├── configGeneral.qml     # Edit mode, theme mode, card appearance & language
│       ├── configBlur.qml        # Background style, KWin blur strength/noise, contrast & wallpaper blur
│       ├── configClock.qml       # Clock style, font, scale & capsule settings
│       ├── configDate.qml        # Date format, font, scale & capsule settings
│       ├── configWeather.qml     # Location search, layout, dynamic color & refresh interval
│       └── configSystem.qml      # Full release list, one-click update/downgrade & local backup manager
├── LICENSE
└── README.md
```

---

## Installation

### Quick Install (One Command)

```bash
curl -fsSL https://raw.githubusercontent.com/SIRIUS-B1T3/kglassc/main/install.sh | bash
```

This downloads the latest release (preserving any existing `~/.config/kglassc/config.json` settings) and installs/upgrades `org.kwin6.camkart` automatically.

### Prerequisites (Arch Linux / CachyOS)

```bash
sudo pacman -S --needed git plasma-sdk python zip
```

### Method 1: Install from GitHub Release (Recommended)

Download the latest `.plasmoid` package from [Releases](https://github.com/SIRIUS-B1T3/kglassc/releases) and install it:

```bash
kpackagetool6 --type Plasma/Applet --install kglassc-v1.3.0.plasmoid
```

### Method 2: Symlink Installation (For Development)

```bash
git clone https://github.com/SIRIUS-B1T3/kglassc.git
cd kglassc
./dev.sh link
```

Then open **Add Widgets** on your KDE Plasma desktop and search for **Cam Saat ve Hava Kartı**.

---

## Automatic Updates & Rollback

Use [`scripts/updater.sh`](scripts/updater.sh) (or shortcuts via `./dev.sh`):

```bash
./scripts/updater.sh check                # Check GitHub Releases for a newer version
./scripts/updater.sh update               # Backup current version + central config, upgrade to latest release
./scripts/updater.sh update v1.0.0        # Install a specific release tag
./scripts/updater.sh list-backups         # List saved rollback snapshots
./scripts/updater.sh rollback             # Roll back to the previous version while keeping settings
./scripts/updater.sh rollback <backup>    # Roll back to a specific backup snapshot
./scripts/updater.sh enable-auto          # Enable daily systemd --user automatic update timer
./scripts/updater.sh disable-auto         # Disable automatic update timer
./scripts/updater.sh status               # Show installed version, backups, central config & timer status
```

Every `update` and `rollback` automatically:
1. Exports your current Plasma widget settings to `~/.config/kglassc/config.json`.
2. Saves a full snapshot of the current plasmoid in `~/.local/share/kglassc/backups/`.
3. Upgrades or restores the plasmoid package.
4. Migrates new defaults and restores `~/.config/kglassc/config.json` into Plasma so your preferences never reset.

---

## Central Configuration (`~/.config/kglassc/config.json`)

Manage your persistent settings directly via [`scripts/config-manager.py`](scripts/config-manager.py) or `./dev.sh config`:

```bash
./dev.sh config init                        # Initialize or migrate new defaults without overwriting user settings
./dev.sh config export                      # Export active Plasma widget settings to ~/.config/kglassc/config.json
./dev.sh config import                      # Restore ~/.config/kglassc/config.json into Plasma appletsrc
./dev.sh config show                        # Display current central configuration
./dev.sh config set General themeMode 2     # Update a setting directly (0=Auto, 1=Light, 2=Dark, 3=Custom)
./dev.sh config reset                       # Back up and reset central config to defaults
```

Before writing to `~/.config/plasma-org.kde.plasma.desktop-appletsrc`, `config-manager.py` always saves a timestamped backup in `~/.config/kglassc/backups/` and modifies only `org.kwin6.camkart` sections without touching other desktop widgets.

---

## Local Development & Testing

```bash
./dev.sh            # Validate metadata.json, main.xml, run qmllint, and open plasmoidviewer
./dev.sh watch      # Watch files and automatically re-lint & restart plasmoidviewer on save
./dev.sh check          # Run JSON, XML, and qmllint validation only
./dev.sh build-plugin   # Compile C++ KF6::WindowSystem KWin blur-behind QML plugin
./dev.sh package        # Build C++ plugin and package kglassc-vX.Y.Z.plasmoid
./dev.sh link       # Symlink repo into ~/.local/share/plasma/plasmoids/org.kwin6.camkart
./dev.sh reload     # Restart plasmashell to reload QML cache on the live desktop
```

---

## Uninstallation

```bash
./scripts/updater.sh disable-auto
kpackagetool6 --type Plasma/Applet --remove org.kwin6.camkart
```

Your central configuration at `~/.config/kglassc/config.json` is kept intact unless you delete it manually.

---

## License

Distributed under the **GNU General Public License v3.0**. See [`LICENSE`](LICENSE) for details.

## Author

**Mehmet Ali Yeşiltaş** — [@SIRIUS-B1T3](https://github.com/SIRIUS-B1T3)
