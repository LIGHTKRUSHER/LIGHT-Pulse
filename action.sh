#!/system/bin/sh
# AxManager Action button: apply the active profile, or Gaming by default.
MODDIR=$(cd "${0%/*}" 2>/dev/null && pwd)
. "$MODDIR/scripts/core.sh"
lp_boot
_cur=$(lp_cfg_get active_profile)
case "$_cur" in
    gaming|daily) exec sh "$MODDIR/scripts/engine.sh" apply "$_cur" ;;
    *) exec sh "$MODDIR/scripts/engine.sh" apply gaming ;;
esac
