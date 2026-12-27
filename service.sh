#!/system/bin/sh
# Boot service: re-apply the active profile and restart Thermal Guard if enabled.
MODDIR=${0%/*}
[ -f "$MODDIR/disable" ] && exit 0

(
    i=0
    while [ "$i" -lt 10 ]; do
        [ "$(getprop sys.boot_completed)" = "1" ] && break
        sleep 1
        i=$((i + 1))
    done
    sh "$MODDIR/scripts/engine.sh" reapply >/dev/null 2>&1
    sh "$MODDIR/scripts/engine.sh" guard-boot >/dev/null 2>&1
) &

exit 0
