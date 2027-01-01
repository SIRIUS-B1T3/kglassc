# Changelog

All notable changes to **kglassc** will be documented in this file.

## [1.3.0] - 2027-01-01

### Added
- **Full In-Widget Update & Rollback Management (`Updater.qml` + `configSystem.qml`)**: Ported from `kglassappstarter` with GitHub Releases listing, automatic Atom XML + `curl` fallback (immune to API 403 rate limits), one-click Update / Reinstall / Downgrade per release, optional auto-install, local version backups (`~/.local/share/kglassc/backups/`, last 3 versions) with size display, Open Folder, Restore, Delete, Delete All, and automatic Plasma restart with desktop notifications.
- **Live In-Widget Central Config Persistence (`ConfigStore.qml`)**: Automatically syncs all widget settings to `~/.config/kglassc/config.json` on change and hydrates them on startup so settings survive upgrades, rollbacks, and re-additions.
- **`kglasscontrol` Blur Engine & Settings Tab (`kglassblur/` + `configBlur.qml` + `GlassBackground.qml`)**:
  - Imported `kglassblur` (`KGlassBlur.BlurHelper`) with `QQuickItem::updatePolish()` frame sync, `1px` anti-aliasing inset, and zero closing-animation flicker.
  - Added dedicated **Blur & Effects** settings tab with Background Style, Desktop Glass Blur, Contrast, Intensity, Saturation, and live KWin **Blur Strength (`1–15`)** & **Noise Strength (`0–14`)** controls.

### Fixed
- **Live Wallpaper Blur Tracking on Widget Move (`GlassBackground.qml`)**: Added global screen position tracking (`posWatchTimer` polling `mapToGlobal(0, 0)`) so moving or resizing the widget anywhere on the desktop immediately re-crops and blurs the exact wallpaper behind its new location instead of keeping the old position's blur.

## [1.2.0] - 2027-01-01

### Added
- **Real KWin 6 Blur Behind & Background Contrast (`KF6::WindowSystem` C++ QML Plugin)**: Added `plugin/` (`libkglasscblurplugin.so` + `qmldir`) implementing exact per-scanline rounded rectangle `QRegion` masking (`roundedRectRegion`) with shadow-padding clipping (`cardShadowPad`), eliminating rectangular corner blur bleed on both Wayland (`org_kde_kwin_blur_manager`) and X11 (`_KDE_NET_WM_BLUR_BEHIND_REGION`).
- **Full KWin Blur Lifecycle Management (`KWinBlurBridge.qml`)**: Implements frame-0 transparent surface (`NoBackground`), `Qt.callLater` + 60 ms settle timer on show, live resize/radius/position updates, clean disable + timer stop on hide, and staggered 60 ms / 380 ms / 900 ms theme-change re-application, with safe fallback when KWin blur is unavailable.
- **Plugin Build Command**: Added `./dev.sh build-plugin` (integrated automatically into `./dev.sh package`).

## [1.1.4] - 2026-12-27

### Fixed
- **Full Card Customization Preserved in Auto Theme**: Restored `Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground` so corner radius (`cardRadius`), opacity (`cardOpacity`), border width (`cardBorderWidth`), gradient, and shadow settings always work in every theme mode, while **Auto (System Theme)** pulls the exact live KDE Plasma palette colors (`sysPalette.window` & `sysPalette.windowText`) without muddy self-blur.

## [1.1.3] - 2026-12-27

### Fixed
- **Native KDE Plasma KWin Blurred Background in Auto Mode**: When `themeMode` is set to **Auto (System Theme)**, `kglassc` now uses `Plasmoid.backgroundHints: PlasmaCore.Types.DefaultBackground` so the widget matches your Plasma panel and other desktop widgets with real KWin compositor wallpaper blur, borders, and colors.
- **Removed Muddy Self-Blur on Custom Card**: Disabled `MultiEffect.blurEnabled` on `glassBase` in Light/Dark/Custom modes (keeping crisp shadow-only `MultiEffect`) and tuned Dark mode to neutral charcoal (`#1e2024`) to eliminate the fuzzy double-edged halo.

## [1.1.2] - 2026-12-27

### Fixed
- **Live Automatic Dark / Light Theme Detection**: Replaced containment-inherited `Kirigami.Theme.backgroundColor` detection with a 3-layer reactive detector using `Qt.styleHints.colorScheme` (`Qt.ColorScheme.Dark` / `Light`), `SystemPalette` (`window` vs `windowText` luminance), and a non-inheriting `Kirigami.Theme.Window` probe so the card reliably switches between dark and light glass in KDE Plasma 6.

## [1.1.1] - 2026-12-27

### Added
- **Automatic Offline Recovery & Backoff Retry**: Weather fetching now retries automatically (`5s → 10s → 15s → 25s → 45s → 60s`) when the system boots before internet is connected, instead of waiting the full refresh interval.
- **Request Timeout Protection**: Added a 12-second timeout that aborts stalled `XMLHttpRequest` calls during early boot DNS/network initialization and schedules a retry.
- **Manual Refresh**: Added a right-click **Refresh Weather** (`Hava Durumunu Yenile`) Plasma contextual action, and clicking the weather card while unloaded (`--°C`) triggers an immediate refresh instead of opening the browser.
- **Deferred Release Check**: Automatically re-runs the GitHub release check once internet connectivity is confirmed by a successful weather fetch.

## [1.1.0] - 2026-12-27

### Added
- **Adaptive Light / Dark Theme Support**: Added `themeMode` (`Auto / System`, `Light`, `Dark`, `Custom`) tracking KDE Plasma's `Kirigami.Theme.backgroundColor` in real time, with automatic contrast adaptation for text, borders, shadows, capsules, badges, and atmospheric particles.
- **Responsive Card Layout**: Added proportional scaling (`uiScale`, adaptive `marginOffset`, clamped `effectiveCardRadius`, `Text.Fit` typography, responsive analog dial geometry, and smart compact/vertical/wide weather breakpoints).
- **Central Persistent Configuration (`~/.config/kglassc/config.json`)**: Added `scripts/config-manager.py` to export, import, migrate, and preserve all widget settings across upgrades, reinstalls, and rollbacks without resetting to defaults.
- **Release-Based Automatic Updater & Rollback**: Added `scripts/updater.sh` supporting GitHub Release checks, `.plasmoid`/tarball upgrades, version snapshots in `~/.local/share/kglassc/backups/`, one-command rollback, and optional `systemd --user` daily auto-update timer.
- **System & Updates Settings Tab (`configSystem.qml`)**: Added a dedicated settings category showing installed version, live GitHub Release check, auto-check toggle, and central config/rollback reference.
- **Packaging Command**: Added `./dev.sh package`, `./dev.sh update`, `./dev.sh rollback`, and `./dev.sh config` shortcuts.

## [1.0.0] - 2026-12-24

### Added
- Initial KDE Plasma 6 release of **kglassc** (`org.kwin6.camkart`) with glassmorphism card, free-form 12×8 grid layout, digital & 4-style analog clock, localized TR/EN date, Open-Meteo live weather & 3-day forecast, synodic moon phases, and dynamic atmospheric animations.
- Added `dev.sh` local lint, preview, watch, symlink, and reload helper.

### Fixed
- Fixed vertical resize handle updating `liveRow` instead of `liveSpanY`.
- Enabled free dragging and resizing beyond grid boundaries and prevented hidden config controls from clamping coordinates.
- Fixed read-only `ComboBox` property bindings, `Plasmoid` reference errors in `configGeneral.qml`, duplicate `cfg_updateInterval`, and `cardGradientAngle` default value.
- Implemented Classic vs Modern weather card vertical layouts and direct localized Weather.com link on click.
