# Changelog

## v1.1.3 - 2026-12-28

- Fixed animation scale slider and animation toggles having no effect: all three Android animation scales were written to the `system` namespace instead of `global`. Profiles, toggles, slider values and restore now use `global` and are verified live.
- Fixed stale version text in the WebUI Info tab and installer output: version is now read dynamically from `module.prop` and shown in the status payload, falling back to the release version.
- Made latency tests more reliable: ICMP ping retries once, then falls back to a TCP/HTTPS connect probe when a carrier blocks ICMP, so "Test connection" and Latency Lab do not falsely fail.
- Installer output now prints the installed plugin version from `module.prop`.

## v1.1.2 - 2026-12-28

- Fixed engine command failures on AxManager: `ksu.moduleInfo()` returns `moduleDir` as an object (`{path:...}`) on AxManager, which broke the working directory and caused `can't cd to {path:...}` / `can't open 'scripts/engine.sh'`. The bridge now extracts and normalizes the path string before passing it as `cwd`.

## v1.1.1 - 2026-12-28

- Fixed WebUI header and status pill overlapping the status bar by loading AxManager insets.css/colors.css, applying safe-area padding with a 32px top fallback, and making the sticky header extend behind the status bar.
- Added a splash loading overlay that appears while the first status read runs and fades out automatically, with a 2.5s fallback timeout.
- Improved bottom navigation and sheet spacing for gesture navigation safe areas.

## v1.1.0 - 2026-12-28

- Added Auto Profile per-App: applies Gaming automatically when a watched app opens and restores the previous profile (none or Daily) when leaving; check interval adjustable with a slider (4-30s).
- Added Game Library with per-game presets: performance/battery/standard mode, downscale slider 0.5-1.0 (off at the right end), optional 60Hz lock, and app icons when the WebUI bridge provides them.
- Added Background Freezer: force-stops selected apps when Gaming starts to free RAM without root.
- Added Latency Lab: multi-host ping (Cloudflare, Google, Quad9, AdGuard), history samples, fastest-route highlight, and recent-samples bars. Gaming profile now requests Wi-Fi low-latency and disables Wi-Fi scan throttling.
- Added battery and thermal history chart (1-minute samples by the background daemon) plus Charging Guard with a temperature slider and notification.
- Added Fine Tuning sliders: animation scale 0.25-1.0x, Thermal Guard warning 38-46C, auto-restore threshold 40-50C, charging warning temperature 36-48C, and Auto Profile poll interval.
- Added Preset Export/Import as JSON (settings, Game Library, Auto list, Freezer list) with copy/download and validated import.
- Combined background daemon handling Thermal Guard, Charging Guard, Auto Profile, and history sampling; lower idle battery cost when guards are off.
- Refreshed WebUI with a dark neon purple and emerald theme, five tabs (Home, Gaming, Tweaks, Network, Info), app pickers, preset editor, chart, and real vector icons with no emoji.
- Added official links (Telegram, MagiskModule, GitHub) to README, module.prop, installer output, and the Info tab; README and changelog remain English and privacy-safe.
- Added home-screen shortcut button when the AxManager WebUI bridge exposes a shortcut API; otherwise the Info tab explains using the plugin card Action button.

## v1.0.0 - 2026-12-28

- Initial release of LIGHT Pulse, a hybrid Root and Non-Root AxManager plugin.
- Added Gaming profile: 0.5x animations, heads-up off, battery saver off, Fixed Performance Mode, Do Not Disturb, optional target game mode and downscale, background cleanup, and root-only kernel tuning (TCP BBR, swappiness, vfs_cache_pressure).
- Added Daily profile: 0.5x animations, heads-up on, Battery Saver on, Fixed Performance Mode off, Do Not Disturb off, and cached data cleanup.
- Added six quick tweaks: Animations 0.5x, Heads-up notifications, Do Not Disturb, Battery Saver, Fixed Performance Mode, and Lock 60Hz.
- Added Smart DNS presets (Off, Automatic, AdGuard DNS, Cloudflare, Custom) with reachability test.
- Added live monitor for battery temperature, battery level, free RAM, active profile, and privilege mode.
- Added Thermal Guard background daemon with 42°C warning and automatic restore at 44°C.
- Added rollback journal, Restore Defaults, automatic restore on uninstall, boot re-apply service, and Action button support.
- Added dark neon WebUI with real vector icons, English and Indonesian localization, and no external dependencies.
