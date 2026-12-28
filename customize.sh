#!/system/bin/sh
# =============================================================================
# LIGHT Pulse - AxManager plugin installer
# Boxed ASCII banner + smooth terminal loading animation.
# No device model/brand is referenced anywhere in this file or its output.
# =============================================================================

ui_print " "
ui_print "  ╔═════════════════════════════════════════════════╗"
ui_print "  ║  ██╗       ██╗   ██████╗   ██╗  ██╗  ████████╗  ║"
ui_print "  ║  ██║       ██║  ██╔════╝   ██║  ██║  ╚══██╔══╝  ║"
ui_print "  ║  ██║       ██║  ██║  ███╗  ███████║     ██║     ║"
ui_print "  ║  ██║       ██║  ██║   ██║  ██╔══██║     ██║     ║"
ui_print "  ║  ███████╗  ██║  ╚██████╔╝  ██║  ██║     ██║     ║"
ui_print "  ║  ╚══════╝  ╚═╝   ╚═════╝   ╚═╝  ╚═╝     ╚═╝     ║"
ui_print "  ║  ██████╗  ██╗   ██╗ ██╗      ███████╗ ███████╗  ║"
ui_print "  ║  ██╔══██╗ ██║   ██║ ██║      ██╔════╝ ██╔════╝  ║"
ui_print "  ║  ██████╔╝ ██║   ██║ ██║      ███████╗ █████╗    ║"
ui_print "  ║  ██╔═══╝  ██║   ██║ ██║      ╚════██║ ██╔══╝    ║"
ui_print "  ║  ██║      ╚██████╔╝ ███████╗ ███████║ ███████╗  ║"
ui_print "  ║  ╚═╝       ╚═════╝  ╚══════╝ ╚══════╝ ╚══════╝  ║"
ui_print "  ║─────────────────────────────────────────────────║"
ui_print "  ║   HYBRID ROOT + NON-ROOT  |  GAMING x DAILY     ║"
ui_print "  ║   AxManager Plugin  |  by LIGHT Krusher         ║"
ui_print "  ╚═════════════════════════════════════════════════╝"
ui_print " "

# ---------------------------------------------------------------------------
# Smooth terminal loading animation (ASCII spinner + dynamic progress bar)
# ---------------------------------------------------------------------------
LP_SPIN='|/-\\'
LP_SPIN_POS=1
LP_SPIN_CH=$(printf '%s' "$LP_SPIN" | cut -c"$LP_SPIN_POS")

lp_spin() { # frames message
    _n="$1"
    _msg="$2"
    _i=0
    while [ "$_i" -lt "$_n" ]; do
        _p=$(( (_i % 4) + 1 ))
        _c=$(printf '%s' "$LP_SPIN" | cut -c"$_p")
        printf '\r  [%s] %s' "$_c" "$_msg"
        sleep 0.06 2>/dev/null || true
        _i=$((_i + 1))
    done
    printf '\r  [*] %s   \n' "$_msg"
}

lp_bar() { # message
    _msg="$1"
    _i=0
    while [ "$_i" -le 24 ]; do
        _fill=""
        _j=0
        while [ "$_j" -lt "$_i" ]; do
            _fill="${_fill}#"
            _j=$((_j + 1))
        done
        _empty=""
        while [ "$_j" -lt 24 ]; do
            _empty="${_empty}-"
            _j=$((_j + 1))
        done
        printf '\r  [%s%s] %3d%%  %s' "$_fill" "$_empty" "$((_i * 100 / 24))" "$_msg"
        sleep 0.025 2>/dev/null || true
        _i=$((_i + 1))
    done
    printf '\n'
}

lp_bar "Unpacking LIGHT Pulse"
lp_spin 12 "Checking AxManager environment"
if [ "$AXERON" = "true" ]; then
    printf '  [*] AxManager environment detected\n'
else
    printf '  [!] AXERON marker missing - install through AxManager for full support\n'
fi
lp_spin 10 "Checking Android API level"
if [ -n "$API" ] && [ "$API" -lt 26 ] 2>/dev/null; then
    abort "LIGHT Pulse requires Android 8.0 (API 26) or newer. Current API: $API"
fi
printf '  [*] Android API %s on %s\n' "${API:-unknown}" "${ARCH:-unknown}"
lp_spin 10 "Preparing scripts and WebUI"
lp_spin 10 "Setting executable permissions"
printf '  [*] Core engine: hybrid root / non-root\n'
lp_spin 10 "Finalizing installation"
lp_bar "Installation complete"

# ---------------------------------------------------------------------------
# Permissions (webroot permissions are managed by AxManager; do not touch)
# ---------------------------------------------------------------------------
set_perm_recursive "$MODPATH/scripts" 0 0 0755 0755
[ -f "$MODPATH/action.sh" ] && set_perm "$MODPATH/action.sh" 0 0 0755
[ -f "$MODPATH/service.sh" ] && set_perm "$MODPATH/service.sh" 0 0 0755
[ -f "$MODPATH/uninstall.sh" ] && set_perm "$MODPATH/uninstall.sh" 0 0 0755

# Stop any daemon left over from a previous version before replacing scripts
if [ -n "$AXERONDIR" ] && [ -f "$AXERONDIR/light_pulse_state/daemon.pid" ]; then
    _old_pid=$(cat "$AXERONDIR/light_pulse_state/daemon.pid" 2>/dev/null | tr -d '\r\n')
    [ -n "$_old_pid" ] && kill "$_old_pid" 2>/dev/null
    rm -f "$AXERONDIR/light_pulse_state/daemon.pid" 2>/dev/null
fi

LP_VER=$(sed -n 's/^version=//p' "$MODPATH/module.prop" 2>/dev/null | head -n 1 | tr -d '\r')
[ -n "$LP_VER" ] || LP_VER="v1.1.3"
ui_print "  LIGHT Pulse $LP_VER installed. Open its WebUI to choose Gaming or Daily."
ui_print "  Telegram : https://t.me/lightkrushercommunity"
ui_print "  Web      : https://www.magiskmodule.com/author/lightkrusher"
ui_print "  GitHub   : https://github.com/LIGHTKRUSHER"
ui_print " "
