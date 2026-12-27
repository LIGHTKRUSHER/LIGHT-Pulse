# LIGHT Pulse

Hybrid Root and Non-Root AxManager plugin that pairs a Gaming profile with a Daily profile and keeps every change reversible.

## Features & Functions

- **Official links:** [Telegram Community](https://t.me/lightkrushercommunity), [MagiskModule](https://www.magiskmodule.com/author/lightkrusher), and [GitHub](https://github.com/LIGHTKRUSHER).
- **Gaming profile:** animations at the saved slider scale, heads-up off, battery saver off, Fixed Performance Mode where supported, Do Not Disturb on, per-game preset (mode, downscale ratio, optional 60Hz lock), Wi-Fi low-latency request, Wi-Fi scan throttling off, background freezer, process cleanup, and root-only kernel tuning (TCP BBR when available, `vm.swappiness=10`, `vm.vfs_cache_pressure=50`).
- **Daily profile:** saved animation scale, heads-up on, Battery Saver on, Fixed Performance Mode off, Do Not Disturb off, and cache cleanup through `pm trim-caches`.
- **Auto Profile per-App:** watches chosen apps every few seconds (slider 4-30s), applies Gaming when a watched app opens, and restores the previous profile (none or Daily) when you leave it.
- **Game Library presets:** per-game performance/battery/standard mode, downscale slider 0.5-1.0 (right end disables downscale), and optional 60Hz lock. Shown with real app icons when the bridge exposes them, otherwise with vector monogram tiles.
- **Background Freezer:** force-stops selected apps when Gaming starts to free RAM without root. Stopped apps relaunch normally when opened.
- **Six quick tweaks:** Animations 0.5x, Heads-up notifications, Do Not Disturb, Battery Saver, Fixed Performance Mode, and Lock 60Hz.
- **Fine Tuning sliders:** animation scale 0.25-1.0x, Thermal Guard warning 38-46C, auto-restore threshold 40-50C, Charging Guard switch, charging warning temperature 36-48C, and Auto Profile check interval 4-30s.
- **Smart DNS and Latency Lab:** Private DNS presets Off, Automatic, AdGuard, Cloudflare, or Custom with reachability test; Latency Lab pings Cloudflare, Google, Quad9, and AdGuard, keeps recent samples, and highlights the fastest route.
- **Battery and thermal history:** the background daemon samples temperature, battery level, and charging state once a minute and draws a chart in the Home tab.
- **Thermal Guard and Charging Guard:** background checks warn when temperature crosses the sliders and auto-restore every tweak at the auto-restore threshold; Charging Guard notifies when the battery gets hot while charging.
- **Hybrid engine:** detects root at runtime, runs kernel tweaks only as root, and reports skipped items honestly in shell mode.
- **Rollback journal and safety net:** every changed setting, property write, and meta action is recorded before it changes. Restore Defaults undoes everything; uninstall restores automatically and stops the daemon.
- **Preset Export/Import:** export settings, Game Library presets, Auto Profile list, and Freezer list as JSON, copy or download it, and import a backup JSON file. Import validates every value.
- **WebUI and extras:** dark neon purple/emerald interface with safe-area padding so the header never touches the status bar, splash loading screen, real vector SVG icons (no emoji), English and Indonesian localization, live monitoring every 5 seconds, boot re-apply service, Action button support, and a home-screen shortcut button when the AxManager bridge provides the API.

## Supported Devices

- Entry-level smartphones with 2020-era hardware or newer (for example Android 10/11+ devices with low-to-mid RAM and 60Hz panels).
- Requires AxManager (Axeron Manager) with its server active in either root mode or shell mode (Shizuku / ADB / wireless debugging).
- Android 8.0 (API 26) or newer; Fixed Performance Mode, `cmd game`, and Wi-Fi low-latency commands need newer platform support and are skipped honestly when unavailable.

## Limitations / Known Issues

- Requires an active AxManager service; WebUI actions, Auto Profile, history sampling, guard notifications, and boot scripts do not run while the server is stopped.
- Non-root shell mode cannot write kernel parameters (`tcp_congestion_control`, `vm.swappiness`, `vm.vfs_cache_pressure`); root-only steps are skipped with an informational line.
- Some OEM ROMs ignore or block specific settings, DND, Fixed Performance Mode, Wi-Fi low-latency, or `cmd game` commands; output reports each skipped item.
- Aggressive battery optimisation may delay or stop the background daemon and boot service; whitelist AxManager if guards, Auto Profile, or history matter to you.
- Auto Profile relies on foreground detection that varies between ROMs; manual profile changes override it until you switch apps, and directly switching between two watched apps restores then re-applies between them.
- Background Freezer cannot keep apps frozen if Android restarts them, and force-stopped apps relaunch normally when opened. It is not a reversible state like settings tweaks.
- The plugin tunes system settings only. It cannot raise FPS beyond what the game and GPU allow, and it never modifies game files or APKs.
- Switching profiles or tapping Restore Defaults reverts manual quick tweaks and sliders recorded in the rollback journal.
