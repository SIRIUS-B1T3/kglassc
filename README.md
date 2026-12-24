# kglassc

<p align="center">
  <strong>A customizable glassmorphism Clock, Date &amp; Weather plasmoid for KDE Plasma 6.</strong>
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
</p>

---

## Overview

**kglassc** (*KDE Glass Clock*, plugin ID: `org.kwin6.camkart`) is a KDE Plasma 6 desktop widget that combines a digital/analog clock, localized date, and live weather card inside a translucent glassmorphism surface.

Every module (Clock, Date, and Weather) sits on an interactive **12×8 grid** and can be freely dragged, resized (including beyond the card bounds), and individually styled as a floating capsule ("mini island") with custom fonts, colors, opacity, corner radius, and shadows.

---

## Features

### Glass Card & Free-Form Layout
- Translucent glass background powered by Qt 6 `MultiEffect` blur and optional drop shadow.
- Solid color or 2-color gradient background (Vertical or Horizontal) with configurable opacity, corner radius, and border styling.
- **Edit Mode (`editMode`)**: Drag and resize the Clock, Date, and Weather blocks freely on a 12×8 guide grid (or out into the surrounding empty space) with persistent coordinates.
- **Per-Block Capsule / Mini Island**: Give any block its own rounded glass capsule with independent background color, opacity, corner radius, and shadow.

### Clock Block
- **Digital** (`HH:MM`) or **Analog** mode.
- 4 analog dial styles: *Minimal*, *Dotted*, *Dotted + 12/3/6/9*, and *Ticks + Numbers*.
- Configurable font family, font scale, and text color.

### Date Block
- Localized **Turkish (`tr`)** and **English (`en`)** day and month names.
- 5 selectable date formats (including compact and two-line layouts).
- Configurable font family, font scale, and text color.

### Weather Block
- Live temperature, humidity, wind speed, and **3-day forecast** powered by [Open-Meteo](https://open-meteo.com/) (no API key required).
- Built-in city/district geocoding search in settings (`geocoding-api.open-meteo.com`).
- **Classic** (centered icon) and **Modern** (side-by-side large icon & temperature) vertical card layouts, plus automatic **horizontal layout** when resized wide.
- **Dynamic Day/Night Styling & Atmospheric Effects**: Automatically adapts capsule colors to weather conditions and day/night state, with animated sun halo/rays, drifting fog, twinkling night stars, falling rain, and snow.
- **Synodic Moon Phases**: Calculates and displays the current moon phase icon on clear nights.
- **Direct Forecast Link**: Clicking the weather card opens the localized Weather.com forecast page for the selected coordinates.

---

## Compatibility

| Component | Requirement |
|---|---|
| Desktop environment | KDE Plasma 6 (`X-Plasma-API-Minimum-Version: 6.0`) |
| UI technology | Qt Quick / QML (Qt 6, Kirigami, KCMUtils, QtQuick.Effects) |
| Development tools | `plasma-sdk` (`plasmoidviewer`), `qmllint` (optional, for local testing) |
| Operating system | Linux with KDE Plasma 6 |

---

## Project Structure

```text
kglassc/
├── metadata.json               # Plasma 6 applet metadata (Id: org.kwin6.camkart)
├── dev.sh                      # Local lint, preview, watch, symlink, and reload helper
├── contents/
│   ├── config/
│   │   ├── config.qml          # Configuration dialog categories
│   │   └── main.xml            # KConfigXT configuration schema
│   ├── icons/                  # Custom SVG icons (weather, wind, humidity, moon phases)
│   └── ui/
│       ├── main.qml            # Main plasmoid UI, 12x8 grid, animations & Open-Meteo API
│       ├── configGeneral.qml   # General, edit mode, card appearance & language settings
│       ├── configClock.qml     # Clock style, font, scale & capsule settings
│       ├── configDate.qml      # Date format, font, scale & capsule settings
│       └── configWeather.qml   # Location search, layout, dynamic color & refresh settings
├── LICENSE
└── README.md
```

---

## Installation

### Prerequisites (Arch Linux / CachyOS)

```bash
sudo pacman -S --needed git plasma-sdk
```

### Method 1: Symlink Installation (Recommended for Development)

```bash
git clone https://github.com/SIRIUS-B1T3/kglassc.git
cd kglassc
./dev.sh link
```

This links the repository directly to `~/.local/share/plasma/plasmoids/org.kwin6.camkart`. Any edits in the repo take effect immediately after reloading Plasma (`./dev.sh reload`).

### Method 2: Manual Copy

```bash
git clone https://github.com/SIRIUS-B1T3/kglassc.git
mkdir -p ~/.local/share/plasma/plasmoids
cp -a kglassc ~/.local/share/plasma/plasmoids/org.kwin6.camkart
```

### Method 3: Install a `.plasmoid` Package

```bash
kpackagetool6 --type Plasma/Applet --install /path/to/kglassc.plasmoid
```

Then open **Add Widgets** on your KDE Plasma desktop and search for **Cam Saat ve Hava Kartı**.

---

## Local Development & Testing

Use the included [`dev.sh`](dev.sh) helper script after making any changes:

```bash
./dev.sh          # Validate metadata.json, main.xml, run qmllint, and open plasmoidviewer
./dev.sh watch    # Watch files and automatically re-lint & restart plasmoidviewer on save
./dev.sh check    # Run JSON, XML, and qmllint validation only
./dev.sh link     # Symlink repo into ~/.local/share/plasma/plasmoids/org.kwin6.camkart
./dev.sh reload   # Restart plasmashell to pick up QML cache changes on the live desktop
```

---

## Uninstallation

```bash
rm -rf -- ~/.local/share/plasma/plasmoids/org.kwin6.camkart
```

Or if installed via `kpackagetool6`:

```bash
kpackagetool6 --type Plasma/Applet --remove org.kwin6.camkart
```

---

## Contributing

Contributions, bug reports, and pull requests are welcome.

1. Fork the repository and create a feature branch.
2. Make your changes and run `./dev.sh check` and `./dev.sh preview` to verify there are no QML or runtime errors.
3. Open a pull request describing your changes.

---

## License

Distributed under the **GNU General Public License v3.0**. See [`LICENSE`](LICENSE) for details.

---

## Author

**Mehmet Ali Yeşiltaş**

- GitHub: [@SIRIUS-B1T3](https://github.com/SIRIUS-B1T3)
- Repository: [SIRIUS-B1T3/kglassc](https://github.com/SIRIUS-B1T3/kglassc)
