# LIGHT Pulse

Hybrid Root and Non-Root AxManager plugin that pairs a Gaming profile with a Daily profile and keeps every change reversible.

## Features & Functions

- **Gaming profile (one tap):** snappy 0.5x animations, heads-up notifications off, battery saver off, Fixed Performance Mode (where supported), Do Not Disturb on, `cmd game mode performance` plus `cmd game downscale 0.8` for an optional target game, background process cleanup, and root-only kernel tuning (TCP BBR when available, `vm.swappiness=10`, `vm.vfs_cache_pressure=50`).
- **Daily profile (one tap):** 0.5x animations, heads-up notifications on, Battery Saver on, Fixed Performance Mode off, Do Not Disturb off, and cached data cleanup through `pm trim-caches`.
- **Six quick tweaks:** Animations 0.5x, Heads-up notifications, Do Not Disturb, Battery Saver, Fixed Performance Mode, and Lock 60Hz (minimum and peak refresh rate pinned to 60Hz).
- **Smart DNS:** switch Private DNS between Off, Automatic (opportunistic), AdGuard DNS, Cloudflare, or a custom hostname, plus a one-tap reachability test.
- **Live monitor:** battery temperature and level, free RAM, active profile, and current privilege mode (Root or Shell) refreshed every few seconds.
- **Thermal Guard:** background check every 15 seconds; warns at 42°C and automatically restores every tweaked setting at 44°C.
- **Hybrid Root and Non-Root engine:** runs through AxManager in either mode. It detects root at runtime and enables kernel-level tweaks only when the server runs as root; shell mode still gets all settings, DND, game, DNS, and monitor features.
- **Safety net:** every modified setting, property write, and meta action is written to a rollback journal before it changes. **Restore Defaults** undoes everything, and the uninstall script restores automatically before removing the plugin.
- **Boot service:** re-applies the active profile after reboot and restarts Thermal Guard if it was enabled.
- **Localized WebUI:** English and Indonesian, with real vector icons, dark neon styling, and no external network dependencies.
- **Action button:** the AxManager plugin card Action button re-applies the active profile, or Gaming when none is active.

## Supported Devices

- Entry-level smartphones with 2020-era hardware or newer (for example Android 10/11+ devices with low-to-mid RAM and 60Hz panels).
- Requires AxManager (Axeron Manager) with its server active in either root mode or shell mode (Shizuku / ADB / wireless debugging).
- Android 8.0 (API 26) or newer; Fixed Performance Mode and `cmd game` features need newer platform support and are skipped honestly when unavailable.

## Limitations / Known Issues

- Requires an active AxManager service; WebUI actions, boot scripts, and Thermal Guard notifications do not run while the server is stopped.
- Non-root shell mode cannot write kernel parameters (`tcp_congestion_control`, `vm.swappiness`, `vm.vfs_cache_pressure`) or other root-only paths; those steps are skipped with an informational line.
- Some OEM ROMs ignore or block specific global settings, Do Not Disturb, Fixed Performance Mode, or `cmd game` commands; the output reports each skipped item instead of pretending it worked.
- Aggressive battery optimisation may delay or stop the Thermal Guard background loop and boot service; whitelist AxManager if notifications or auto-restore matter to you.
- The plugin tunes system settings only. It cannot raise FPS beyond what the game and GPU allow, and it never modifies game files or APKs.
- Switching profiles or tapping Restore Defaults also reverts manual quick tweaks recorded in the rollback journal.
