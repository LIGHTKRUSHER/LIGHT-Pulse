#!/system/bin/sh
# =============================================================================
# LIGHT Pulse - shared core library (POSIX sh / BusyBox ash)
# Handles state paths, logging, settings/proc writes with a rollback journal,
# and safe restore in both root and non-root (shell) modes.
# =============================================================================

LP_OK=0
LP_ERR=0
LP_SKIP=0
LP_ACTION_TAG="general"
LP_ALLOW_EMPTY=0

lp_boot() {
    LP_MODDIR="${LP_MODDIR:-${MODDIR:-}}"
    if [ -z "$LP_MODDIR" ]; then
        LP_MODDIR=$(cd "${0%/*}/.." 2>/dev/null && pwd)
    fi
    _lp_base="${AXERONDIR:-$LP_MODDIR/.state}"
    LP_STATE="$_lp_base/light_pulse_state"
    if ! mkdir -p "$LP_STATE" 2>/dev/null; then
        LP_STATE="$LP_MODDIR/.state"
        mkdir -p "$LP_STATE" 2>/dev/null
    fi
    LP_JOURNAL="$LP_STATE/journal.tsv"
    LP_CONFIG="$LP_STATE/config"
    LP_ACTIVITY="$LP_STATE/activity.log"
    LP_EVENTS="$LP_STATE/events.log"
    LP_GUARD_PID="$LP_STATE/guard.pid"
    LP_TAB=$(printf '\t')
    touch "$LP_JOURNAL" "$LP_CONFIG" "$LP_ACTIVITY" "$LP_EVENTS" 2>/dev/null
}

# ---------------------------------------------------------------------------
# Output helpers (parsed by the WebUI)
# ---------------------------------------------------------------------------
lp_ok()   { LP_OK=$((LP_OK + 1));     printf '[OK] %s\n' "$*"; }
lp_err()  { LP_ERR=$((LP_ERR + 1));   printf '[ERR] %s\n' "$*"; }
lp_skip() { LP_SKIP=$((LP_SKIP + 1)); printf '[SKIP] %s\n' "$*"; }
lp_info() { printf '[INFO] %s\n' "$*"; }

lp_log() {
    printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)" "$*" >> "$LP_ACTIVITY" 2>/dev/null
    _n=$(wc -l < "$LP_ACTIVITY" 2>/dev/null | tr -d ' ')
    if [ "${_n:-0}" -gt 200 ]; then
        tail -n 200 "$LP_ACTIVITY" > "$LP_ACTIVITY.tmp" 2>/dev/null && mv "$LP_ACTIVITY.tmp" "$LP_ACTIVITY" 2>/dev/null
    fi
}

lp_event() {
    printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)" "$*" >> "$LP_EVENTS" 2>/dev/null
    _n=$(wc -l < "$LP_EVENTS" 2>/dev/null | tr -d ' ')
    if [ "${_n:-0}" -gt 60 ]; then
        tail -n 60 "$LP_EVENTS" > "$LP_EVENTS.tmp" 2>/dev/null && mv "$LP_EVENTS.tmp" "$LP_EVENTS" 2>/dev/null
    fi
}

lp_finish() {
    if [ "$LP_ERR" -gt 0 ] && [ "$LP_OK" -eq 0 ]; then
        _r=fail
    elif [ "$LP_ERR" -gt 0 ]; then
        _r=partial
    elif [ "$LP_OK" -eq 0 ] && [ "$LP_SKIP" -gt 0 ] && [ "$LP_ALLOW_EMPTY" != "1" ]; then
        _r=fail
    else
        _r=ok
    fi
    printf '::result:%s\n' "$_r"
    lp_log "$LP_ACTION_TAG result=$_r ok=$LP_OK err=$LP_ERR skip=$LP_SKIP"
}

# ---------------------------------------------------------------------------
# Config key=value store
# ---------------------------------------------------------------------------
lp_cfg_get() {
    grep -m1 "^$1=" "$LP_CONFIG" 2>/dev/null | cut -d= -f2-
}

lp_cfg_set() {
    _tmp="$LP_CONFIG.tmp"
    grep -v "^$1=" "$LP_CONFIG" > "$_tmp" 2>/dev/null || : > "$_tmp"
    printf '%s=%s\n' "$1" "$2" >> "$_tmp"
    mv "$_tmp" "$LP_CONFIG" 2>/dev/null
}

# ---------------------------------------------------------------------------
# Privilege + device helpers
# ---------------------------------------------------------------------------
lp_uid() { id -u 2>/dev/null; }
lp_root() { [ "$(lp_uid)" = "0" ]; }
lp_api() { getprop ro.build.version.sdk 2>/dev/null; }

lp_temp() {
    dumpsys battery 2>/dev/null | awk -F': ' '/ temperature:/{gsub(/ /, "", $2); print int($2 / 10); exit}'
}

lp_level() {
    dumpsys battery 2>/dev/null | awk -F': ' '/ level:/{gsub(/ /, "", $2); print int($2); exit}'
}

lp_ram_free() {
    awk '/MemAvailable:/{printf "%d", $2 / 1024; exit}' /proc/meminfo 2>/dev/null
}

lp_ram_total() {
    awk '/MemTotal:/{printf "%d", $2 / 1024; exit}' /proc/meminfo 2>/dev/null
}

# ---------------------------------------------------------------------------
# Rollback journal: type <TAB> a <TAB> b <TAB> old
#   setting <ns> <key> <old|"null">
#   file    <path> - <old>
#   meta    <dnd|power-fixed-perf|game-mode> <pkg|-> <old>
# ---------------------------------------------------------------------------
lp_journal_has() {
    [ -f "$LP_JOURNAL" ] || return 1
    awk -F'\t' -v t="$1" -v a="$2" -v b="$3" \
        '$1 == t && $2 == a && $3 == b { f = 1 } END { exit(f ? 0 : 1) }' "$LP_JOURNAL" 2>/dev/null
}

lp_journal_add() {
    lp_journal_has "$1" "$2" "$3" && return 0
    printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >> "$LP_JOURNAL"
}

lp_get() { settings get "$1" "$2" 2>/dev/null | tr -d '\r'; }

lp_set() { # ns key value
    _old=$(lp_get "$1" "$2")
    if [ "$_old" = "$3" ]; then
        lp_info "$1/$2 already $3"
        return 0
    fi
    case "$_old" in ''|null) _old="null" ;; esac
    lp_journal_add setting "$1" "$2" "$_old"
    if settings put "$1" "$2" "$3" >/dev/null 2>&1; then
        _new=$(lp_get "$1" "$2")
        if [ "$_new" = "$3" ]; then
            lp_ok "set $1/$2 = $3"
            return 0
        fi
        lp_err "verify failed for $1/$2 (got '$_new')"
        return 1
    fi
    lp_err "settings put failed for $1/$2"
    return 1
}

lp_del() { # ns key
    _old=$(lp_get "$1" "$2")
    case "$_old" in ''|null)
        lp_info "$1/$2 already unset"
        return 0
        ;;
    esac
    lp_journal_add setting "$1" "$2" "$_old"
    if settings delete "$1" "$2" >/dev/null 2>&1; then
        _new=$(lp_get "$1" "$2")
        case "$_new" in ''|null)
            lp_ok "unset $1/$2"
            return 0
            ;;
        esac
        lp_err "verify failed unsetting $1/$2"
        return 1
    fi
    lp_err "settings delete failed for $1/$2"
    return 1
}

lp_sys_write() { # path value label  (root only)
    if ! lp_root; then
        lp_info "$3 skipped (root only)"
        return 0
    fi
    if [ ! -e "$1" ]; then
        lp_info "$3 not available on this kernel"
        return 0
    fi
    _old=$(cat "$1" 2>/dev/null | tr -d '\n')
    if [ "$_old" = "$2" ]; then
        lp_info "$3 already $2"
        return 0
    fi
    lp_journal_add file "$1" "-" "$_old"
    if printf '%s\n' "$2" > "$1" 2>/dev/null; then
        _new=$(cat "$1" 2>/dev/null | tr -d '\n')
        if [ "$_new" = "$2" ]; then
            lp_ok "set $3 = $2 (root)"
            return 0
        fi
        lp_err "verify failed for $3"
        return 1
    fi
    lp_err "write failed for $3"
    return 1
}

lp_fixed_perf() { # true|false
    _want="$1"
    if cmd power set-fixed-performance-mode-enabled "$_want" >/dev/null 2>&1; then
        lp_journal_add meta power-fixed-perf "-" "false"
        lp_cfg_set fixedperf "$_want"
        lp_ok "fixed performance mode -> $_want"
        return 0
    fi
    lp_cfg_set fixedperf "$_want"
    lp_skip "fixed performance mode not supported on this ROM"
    return 0
}

lp_dnd_apply() { # on|off
    _want="$1"
    _z=$(lp_get global zen_mode)
    case "$_z" in ''|null|0) _old=off ;; *) _old=on ;; esac
    if cmd notification set_dnd "$_want" >/dev/null 2>&1; then
        lp_journal_add meta dnd "-" "$_old"
        lp_ok "Do Not Disturb -> $_want"
        return 0
    fi
    lp_skip "DND is restricted by this ROM"
    return 0
}

lp_game_apply() { # pkg mode scale
    _pkg="$1"
    _mode="$2"
    _scale="$3"
    if [ -z "$_pkg" ]; then
        lp_info "no target game selected (optional)"
        return 0
    fi
    if cmd game mode "$_mode" "$_pkg" >/dev/null 2>&1; then
        lp_journal_add meta game-mode "$_pkg" "reset"
        lp_ok "game mode $_mode -> $_pkg"
    else
        lp_skip "cmd game mode unsupported for $_pkg"
    fi
    if [ -n "$_scale" ] && [ "$_scale" != "disable" ]; then
        if cmd game downscale "$_scale" "$_pkg" >/dev/null 2>&1; then
            lp_journal_add meta game-mode "$_pkg" "reset"
            lp_ok "game downscale $_scale -> $_pkg"
        else
            lp_skip "cmd game downscale unsupported for $_pkg"
        fi
    fi
}

# ---------------------------------------------------------------------------
# Restore everything recorded in the journal (reverse order)
# ---------------------------------------------------------------------------
lp_restore_all() {
    if [ ! -s "$LP_JOURNAL" ]; then
        lp_info "no saved changes to restore"
        return 0
    fi
    _rev="$LP_STATE/journal.rev"
    awk '{ l[NR] = $0 } END { for (i = NR; i >= 1; i--) print l[i] }' "$LP_JOURNAL" > "$_rev"
    while IFS="$LP_TAB" read -r _t _a _b _o; do
        [ -n "$_t" ] || continue
        case "$_t" in
            setting)
                if [ "$_o" = "null" ] || [ -z "$_o" ]; then
                    settings delete "$_a" "$_b" >/dev/null 2>&1
                    _now=$(lp_get "$_a" "$_b")
                    case "$_now" in ''|null) lp_ok "restored $_a/$_b (unset)" ;; *) lp_err "restore failed $_a/$_b" ;; esac
                else
                    settings put "$_a" "$_b" "$_o" >/dev/null 2>&1
                    _now=$(lp_get "$_a" "$_b")
                    if [ "$_now" = "$_o" ]; then
                        lp_ok "restored $_a/$_b = $_o"
                    else
                        lp_err "restore failed $_a/$_b"
                    fi
                fi
                ;;
            file)
                if lp_root; then
                    printf '%s\n' "$_o" > "$_a" 2>/dev/null
                    _now=$(cat "$_a" 2>/dev/null | tr -d '\n')
                    if [ "$_now" = "$_o" ]; then
                        lp_ok "restored $_a = $_o"
                    else
                        lp_err "restore failed $_a"
                    fi
                else
                    lp_skip "root-only restore skipped: $_a"
                fi
                ;;
            meta)
                case "$_a" in
                    dnd)
                        if cmd notification set_dnd "${_o:-off}" >/dev/null 2>&1; then
                            lp_ok "restored DND -> ${_o:-off}"
                        else
                            lp_err "restore DND failed"
                        fi
                        ;;
                    power-fixed-perf)
                        if cmd power set-fixed-performance-mode-enabled false >/dev/null 2>&1; then
                            lp_ok "restored fixed performance mode -> false"
                        else
                            lp_err "restore fixed performance mode failed"
                        fi
                        lp_cfg_set fixedperf false
                        ;;
                    game-mode)
                        if [ -n "$_b" ] && [ "$_b" != "-" ]; then
                            cmd game mode standard "$_b" >/dev/null 2>&1
                            cmd game downscale disable "$_b" >/dev/null 2>&1
                            lp_ok "restored game mode for $_b"
                        fi
                        ;;
                esac
                ;;
        esac
    done < "$_rev"
    : > "$LP_JOURNAL"
    rm -f "$_rev" 2>/dev/null
}
