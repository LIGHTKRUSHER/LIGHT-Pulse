#!/system/bin/sh
# Restore every saved change, stop the background daemon and clean state.
MODDIR=${0%/*}
if [ -f "$MODDIR/scripts/core.sh" ]; then
    . "$MODDIR/scripts/core.sh"
    lp_boot
    _pid=$(cat "$LP_DAEMON_PID" 2>/dev/null | tr -d '\r\n')
    [ -n "$_pid" ] && kill "$_pid" 2>/dev/null
    lp_restore_all >/dev/null 2>&1
    rm -rf "$LP_STATE" 2>/dev/null
fi
exit 0
