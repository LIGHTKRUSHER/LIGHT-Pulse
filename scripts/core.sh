#!/system/bin/sh
# =============================================================================
# LIGHT Pulse - shared core library (POSIX sh / BusyBox ash)
# State paths, logging, config store, settings/proc writes with rollback
# journal, ping/foreground/history helpers and safe restore.
# =============================================================================

LP_OK=0
LP_ERR=0
LP_SKIP=0
LP_ACTION_TAG="general"
LP_ALLOW_EMPTY=0
LP_TAB=$(printf '\t')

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
    LP_HISTORY="$LP_STATE/history.log"
    LP_LATENCY="$LP_STATE/latency.log"
    LP_GAMES="$LP_STATE/games.tsv"
    LP_FREEZE="$LP_STATE/freeze.list"
    LP_AUTO="$LP_STATE/auto.list"
    LP_DAEMON_PID="$LP_STATE/daemon.pid"
    LP_GUARD_PID="$LP_DAEMON_PID"
    touch "$LP_JOURNAL" "$LP_CONFIG" "$LP_ACTIVITY" "$LP_EVENTS" "$LP_HISTORY" \
        "$LP_LATENCY" "$LP_GAMES" "$LP_FREEZE" "$LP_AUTO" 2>/dev/null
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
    if [ "${_n:-0}" -gt 240 ]; then
        tail -n 240 "$LP_ACTIVITY" > "$LP_ACTIVITY.tmp" 2>/dev/null && mv "$LP_ACTIVITY.tmp" "$LP_ACTIVITY" 2>/dev/null
    fi
}

lp_event() {
    printf '%s  %s\n' "$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)" "$*" >> "$LP_EVENTS" 2>/dev/null
    _n=$(wc -l < "$LP_EVENTS" 2>/dev/null | tr -d ' ')
    if [ "${_n:-0}" -gt 80 ]; then
        tail -n 80 "$LP_EVENTS" > "$LP_EVENTS.tmp" 2>/dev/null && mv "$LP_EVENTS.tmp" "$LP_EVENTS" 2>/dev/null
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

lp_notify() {
    cmd notification post -S bigtext -t "${2:-LIGHT Pulse}" light_pulse "$1" >/dev/null 2>&1
}

# ---------------------------------------------------------------------------
# Config key=value store
# ---------------------------------------------------------------------------
lp_cfg_get() {
    awk -v k="$1" 'index($0, k "=") == 1 { print substr($0, length(k) + 2); exit }' "$LP_CONFIG" 2>/dev/null
}

lp_cfg_set() {
    _tmp="$LP_CONFIG.tmp.$$"
    awk -v k="$1" 'index($0, k "=") != 1 { print }' "$LP_CONFIG" > "$_tmp" 2>/dev/null || : > "$_tmp"
    printf '%s=%s\n' "$1" "$2" >> "$_tmp"
    mv "$_tmp" "$LP_CONFIG" 2>/dev/null
}

lp_cfg_del() {
    _tmp="$LP_CONFIG.tmp.$$"
    awk -v k="$1" 'index($0, k "=") != 1 { print }' "$LP_CONFIG" > "$_tmp" 2>/dev/null || : > "$_tmp"
    mv "$_tmp" "$LP_CONFIG" 2>/dev/null
}

lp_cfg_int() { # key default min max
    _v=$(lp_cfg_get "$1")
    case "$_v" in ''|*[!0-9]*) _v="$2" ;; esac
    [ "$_v" -lt "$3" ] 2>/dev/null && _v="$3"
    [ "$_v" -gt "$4" ] 2>/dev/null && _v="$4"
    printf '%s' "$_v"
}

# ---------------------------------------------------------------------------
# Privilege + device helpers
# ---------------------------------------------------------------------------
lp_uid() { id -u 2>/dev/null; }
lp_root() { [ "$(lp_uid)" = "0" ]; }
lp_api() { getprop ro.build.version.sdk 2>/dev/null; }

lp_version() {
    _v=$(sed -n 's/^version=//p' "$LP_MODDIR/module.prop" 2>/dev/null | head -n 1 | tr -d '\r"\\')
    printf '%s' "${_v:-unknown}"
}

lp_temp() {
    dumpsys battery 2>/dev/null | awk -F': ' '/ temperature:/{gsub(/ /, "", $2); print int($2 / 10); exit}'
}

lp_level() {
    dumpsys battery 2>/dev/null | awk -F': ' '/ level:/{gsub(/ /, "", $2); print int($2); exit}'
}

lp_charging() {
    if dumpsys battery 2>/dev/null | grep -qE 'AC powered: true|USB powered: true|Wireless powered: true|Dock powered: true|status: 2'; then
        echo 1
    else
        echo 0
    fi
}

lp_ram_free() {
    awk '/MemAvailable:/{printf "%d", $2 / 1024; exit}' /proc/meminfo 2>/dev/null
}

lp_ram_total() {
    awk '/MemTotal:/{printf "%d", $2 / 1024; exit}' /proc/meminfo 2>/dev/null
}

# Foreground package of the top activity (best effort across ROMs)
lp_foreground_pkg() {
    _p=$(dumpsys activity activities 2>/dev/null | awk '/mResumedActivity|topResumedActivity|ResumedActivity:/{ print; exit }' \
        | sed -n 's/.* \([A-Za-z0-9._]*\)\/[^ ]*.*/\1/p')
    if [ -z "$_p" ]; then
        _p=$(dumpsys window 2>/dev/null | awk '/mCurrentFocus|mFocusedApp/{ print; exit }' \
            | sed -n 's/.* \([A-Za-z0-9._]*\)\/[^ ]*.*/\1/p')
    fi
    printf '%s' "$_p"
}

# Parse ping output into average ms (empty when no reply)
lp_ping_parse() {
    awk '
        /min\/avg\/max/ {
            for (i = 1; i <= NF; i++) {
                if ($i ~ /^[0-9.]+\/[0-9.]+\/[0-9.]+/) {
                    split($i, a, "/"); printf "%.1f", a[2]; found = 1; exit
                }
            }
        }
        /time=/ && !found { sub(/^.*time=/, ""); sub(/ .*$/, ""); printf "%.1f", $0; exit }
    '
}

# TCP/HTTPS connect fallback in ms (for networks that block ICMP)
lp_tcp_ms() { # host [port]
    _thost="$1"
    _tport="${2:-443}"
    _curl=$(command -v curl 2>/dev/null)
    [ -n "$_curl" ] || { [ -x /system/bin/curl ] && _curl=/system/bin/curl; }
    if [ -n "$_curl" ]; then
        _ct=$("$_curl" -sk -o /dev/null --connect-timeout 2 --max-time 3 -w '%{time_connect}' "https://$_thost:$_tport" 2>/dev/null | tr -d '\r\n')
        case "$_ct" in
            ''|*.*.*|*[!0-9.]*) ;;
            *)
                _ms=$(awk -v t="$_ct" 'BEGIN { if (t + 0 > 0 && t + 0 < 10) printf "%.1f", t * 1000 }')
                if [ -n "$_ms" ]; then printf '%s' "$_ms"; return 0; fi
                ;;
        esac
    fi
    _nc=$(command -v nc 2>/dev/null)
    [ -n "$_nc" ] || { [ -x /system/bin/nc ] && _nc=/system/bin/nc; }
    if [ -n "$_nc" ]; then
        _t1=$(date +%s%N 2>/dev/null | tr -d '\r\n')
        case "$_t1" in ''|*[!0-9]*) return 1 ;; esac
        if "$_nc" -w 2 "$_thost" "$_tport" </dev/null >/dev/null 2>&1; then
            _t2=$(date +%s%N 2>/dev/null | tr -d '\r\n')
            case "$_t2" in ''|*[!0-9]*) return 1 ;; esac
            _ms=$(( (_t2 - _t1) / 1000000 ))
            [ "$_ms" -lt 1 ] && _ms=1
            printf '%s.0' "$_ms"
            return 0
        fi
    fi
    return 1
}

# Latency in ms: ICMP ping first, retry once, then TCP/HTTPS fallback
lp_ping_avg() {
    _host="$1"
    _ping=$(command -v ping 2>/dev/null)
    [ -n "$_ping" ] || { [ -x /system/bin/ping ] && _ping=/system/bin/ping; }
    if [ -n "$_ping" ]; then
        _ms=$("$_ping" -c 2 -W 2 "$_host" 2>/dev/null | lp_ping_parse)
        [ -n "$_ms" ] || _ms=$("$_ping" -c 1 -W 3 "$_host" 2>/dev/null | lp_ping_parse)
        if [ -n "$_ms" ]; then
            printf '%s' "$_ms"
            return 0
        fi
    fi
    lp_tcp_ms "$_host" 443
}

lp_history_sample() {
    _now=$(date +%s 2>/dev/null)
    _last=$(cat "$LP_STATE/.hist_last" 2>/dev/null | tr -d '\r\n')
    [ -n "$_now" ] || return 0
    if [ -n "$_last" ] && [ $((_now - _last)) -lt 55 ] 2>/dev/null; then
        return 0
    fi
    _t=$(lp_temp)
    [ -n "$_t" ] || return 0
    _l=$(lp_level)
    _c=$(lp_charging)
    printf '%s|%s|%s|%s\n' "$_now" "$_t" "${_l:-0}" "$_c" >> "$LP_HISTORY" 2>/dev/null
    printf '%s\n' "$_now" > "$LP_STATE/.hist_last" 2>/dev/null
    _n=$(wc -l < "$LP_HISTORY" 2>/dev/null | tr -d ' ')
    if [ "${_n:-0}" -gt 1440 ]; then
        tail -n 1440 "$LP_HISTORY" > "$LP_HISTORY.tmp" 2>/dev/null && mv "$LP_HISTORY.tmp" "$LP_HISTORY" 2>/dev/null
    fi
}

lp_latency_append() { # host ms
    printf '%s|%s|%s\n' "$(date +%s 2>/dev/null)" "$1" "$2" >> "$LP_LATENCY" 2>/dev/null
    _n=$(wc -l < "$LP_LATENCY" 2>/dev/null | tr -d ' ')
    if [ "${_n:-0}" -gt 120 ]; then
        tail -n 120 "$LP_LATENCY" > "$LP_LATENCY.tmp" 2>/dev/null && mv "$LP_LATENCY.tmp" "$LP_LATENCY" 2>/dev/null
    fi
}

# ---------------------------------------------------------------------------
# Game library presets: pkg <TAB> mode <TAB> downscale <TAB> lock60
# ---------------------------------------------------------------------------
lp_game_preset() { # pkg -> sets G_MODE G_SCALE G_LOCK
    G_MODE=performance
    G_SCALE=0.8
    G_LOCK=0
    _line=$(awk -F'\t' -v p="$1" '$1 == p { print $2 "\t" $3 "\t" $4; exit }' "$LP_GAMES" 2>/dev/null)
    if [ -n "$_line" ]; then
        _old_ifs="$IFS"
        IFS="$LP_TAB"
        set -- $_line
        IFS="$_old_ifs"
        [ -n "$1" ] && G_MODE="$1"
        [ -n "$2" ] && G_SCALE="$2"
        [ -n "$3" ] && G_LOCK="$3"
    fi
}

lp_game_store() { # pkg mode scale lock
    _tmp="$LP_GAMES.tmp.$$"
    awk -F'\t' -v p="$1" '$1 != p { print }' "$LP_GAMES" > "$_tmp" 2>/dev/null || : > "$_tmp"
    printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >> "$_tmp"
    mv "$_tmp" "$LP_GAMES" 2>/dev/null
}

lp_valid_pkg() {
    case "$1" in
        ''|*[!A-Za-z0-9._]*) return 1 ;;
        .*|*.) return 1 ;;
    esac
    return 0
}

# ---------------------------------------------------------------------------
# Rollback journal: type <TAB> a <TAB> b <TAB> old
#   setting <ns> <key> <old|"null">
#   file    <path> - <old>
#   meta    <dnd|power-fixed-perf|game-mode|wifi-low-latency> <pkg|-> <old>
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

lp_lock60_apply() {
    lp_set system peak_refresh_rate 60.0
    lp_set system min_refresh_rate 60.0
}

lp_lock60_clear() {
    lp_del system peak_refresh_rate
    lp_del system min_refresh_rate
}

# ---------------------------------------------------------------------------
# Restore everything recorded in the journal (reverse order)
# ---------------------------------------------------------------------------
lp_restore_all() {
    if [ ! -s "$LP_JOURNAL" ]; then
        lp_info "no saved changes to restore"
        return 0
    fi
    _rev="$LP_STATE/journal.rev.$$"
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
                    wifi-low-latency)
                        if cmd wifi force-low-latency-mode disabled >/dev/null 2>&1; then
                            lp_ok "restored Wi-Fi low-latency mode -> disabled"
                        fi
                        ;;
                esac
                ;;
        esac
    done < "$_rev"
    : > "$LP_JOURNAL"
    rm -f "$_rev" 2>/dev/null
}
