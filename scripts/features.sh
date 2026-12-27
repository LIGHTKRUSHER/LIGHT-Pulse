#!/system/bin/sh
# =============================================================================
# LIGHT Pulse - extended features (sourced by engine.sh)
# Game library presets, background freezer, auto profile per app, network
# latency lab, battery/thermal history, charging guard, preset export/import
# and the combined background daemon (thermal + charging + auto + history).
# =============================================================================

# ---------------------------------------------------------------------------
# Game library
# ---------------------------------------------------------------------------
do_games() {
    _sep=""
    printf '{"games":['
    while IFS="$LP_TAB" read -r _p _m _s _l; do
        [ -n "$_p" ] || continue
        lp_valid_pkg "$_p" || continue
        case "$_m" in standard|performance|battery) ;; *) _m=performance ;; esac
        case "$_s" in disable|0.5|0.6|0.7|0.8|0.9|1.0|1) ;; *) _s=0.8 ;; esac
        case "$_l" in 0|1) ;; *) _l=0 ;; esac
        printf '%s{"pkg":"%s","mode":"%s","scale":"%s","lock":%s}' "$_sep" "$_p" "$_m" "$_s" "$_l"
        _sep=","
    done < "$LP_GAMES"
    printf ']}\n'
}

do_game_set() {
    _pkg="$1"
    _mode="$2"
    _scale="$3"
    _lock="$4"
    LP_ACTION_TAG="game-set:$_pkg"
    if ! lp_valid_pkg "$_pkg"; then
        lp_err "invalid package name"
        lp_finish
        exit 1
    fi
    case "$_mode" in standard|performance|battery) ;; *) lp_err "mode must be standard, performance or battery"; lp_finish; exit 1 ;; esac
    case "$_scale" in disable|0.5|0.6|0.7|0.8|0.9|1.0) ;; *) lp_err "scale must be disable or 0.5-1.0"; lp_finish; exit 1 ;; esac
    case "$_lock" in 0|1|true|false) ;; *) lp_err "lock must be 0 or 1"; lp_finish; exit 1 ;; esac
    case "$_lock" in true) _lock=1 ;; false) _lock=0 ;; esac
    lp_game_store "$_pkg" "$_mode" "$_scale" "$_lock"
    lp_ok "preset saved for $_pkg ($_mode, scale $_scale, lock60=$_lock)"
    if [ "$(lp_cfg_get active_profile)" = "gaming" ] && [ "$(lp_cfg_get game_package)" = "$_pkg" ]; then
        lp_game_apply "$_pkg" "$_mode" "$_scale"
        if [ "$_lock" = "1" ]; then lp_lock60_apply; fi
    fi
    lp_finish
}

do_game_del() {
    _pkg="$1"
    LP_ACTION_TAG="game-del:$_pkg"
    if ! lp_valid_pkg "$_pkg"; then
        lp_err "invalid package name"
        lp_finish
        exit 1
    fi
    _tmp="$LP_GAMES.tmp.$$"
    awk -F'\t' -v p="$_pkg" '$1 != p { print }' "$LP_GAMES" > "$_tmp" 2>/dev/null || : > "$_tmp"
    mv "$_tmp" "$LP_GAMES" 2>/dev/null
    lp_ok "preset removed for $_pkg"
    lp_finish
}

# ---------------------------------------------------------------------------
# Background freezer (force-stop listed packages while Gaming is active)
# ---------------------------------------------------------------------------
freeze_apply() {
    _exclude="${1:-$(lp_cfg_get game_package)}"
    _n=0
    _failed=0
    while IFS= read -r _p; do
        [ -n "$_p" ] || continue
        lp_valid_pkg "$_p" || continue
        [ "$_p" = "$_exclude" ] && continue
        if am force-stop "$_p" >/dev/null 2>&1; then
            _n=$((_n + 1))
        else
            _failed=$((_failed + 1))
        fi
    done < "$LP_FREEZE"
    if [ "$_n" -gt 0 ]; then
        lp_ok "background freezer force-stopped $_n app(s)"
    elif [ "$_failed" -gt 0 ]; then
        lp_skip "background freezer could not stop $_failed app(s)"
    fi
}

do_freeze_add() {
    _pkg="$1"
    LP_ACTION_TAG="freeze-add:$_pkg"
    if ! lp_valid_pkg "$_pkg"; then
        lp_err "invalid package name"
        lp_finish
        exit 1
    fi
    if ! grep -qxF "$_pkg" "$LP_FREEZE" 2>/dev/null; then
        printf '%s\n' "$_pkg" >> "$LP_FREEZE"
    fi
    lp_ok "added to background freezer: $_pkg"
    lp_finish
}

do_freeze_del() {
    _pkg="$1"
    LP_ACTION_TAG="freeze-del:$_pkg"
    grep -vxF "$_pkg" "$LP_FREEZE" > "$LP_FREEZE.tmp.$$" 2>/dev/null || : > "$LP_FREEZE.tmp.$$"
    mv "$LP_FREEZE.tmp.$$" "$LP_FREEZE" 2>/dev/null
    lp_ok "removed from background freezer: $_pkg"
    lp_finish
}

do_lists() {
    _sep=""
    printf '{"auto":['
    while IFS= read -r _p; do
        [ -n "$_p" ] || continue
        lp_valid_pkg "$_p" || continue
        printf '%s"%s"' "$_sep" "$_p"
        _sep=","
    done < "$LP_AUTO"
    printf '],"freeze":['
    _sep=""
    while IFS= read -r _p; do
        [ -n "$_p" ] || continue
        lp_valid_pkg "$_p" || continue
        printf '%s"%s"' "$_sep" "$_p"
        _sep=","
    done < "$LP_FREEZE"
    printf ']}\n'
}

# ---------------------------------------------------------------------------
# Auto profile per app
# ---------------------------------------------------------------------------
do_auto_add() {
    _pkg="$1"
    LP_ACTION_TAG="auto-add:$_pkg"
    if ! lp_valid_pkg "$_pkg"; then
        lp_err "invalid package name"
        lp_finish
        exit 1
    fi
    if ! grep -qxF "$_pkg" "$LP_AUTO" 2>/dev/null; then
        printf '%s\n' "$_pkg" >> "$LP_AUTO"
    fi
    lp_ok "auto profile watches: $_pkg"
    ensure_daemon
    lp_finish
}

do_auto_del() {
    _pkg="$1"
    LP_ACTION_TAG="auto-del:$_pkg"
    grep -vxF "$_pkg" "$LP_AUTO" > "$LP_AUTO.tmp.$$" 2>/dev/null || : > "$LP_AUTO.tmp.$$"
    mv "$LP_AUTO.tmp.$$" "$LP_AUTO" 2>/dev/null
    lp_ok "auto profile no longer watches: $_pkg"
    lp_finish
}

auto_exit_if_active() {
    _ap=$(lp_cfg_get auto_active_pkg)
    [ -n "$_ap" ] || return 0
    _prev=$(lp_cfg_get auto_prev)
    lp_restore_all >/dev/null 2>&1
    lp_cfg_del auto_active_pkg
    case "$_prev" in
        daily) apply_daily >/dev/null 2>&1 ;;
        *) lp_cfg_set active_profile none ;;
    esac
    lp_event "Auto Profile: left $_ap, restored (${_prev:-none})"
    lp_log "auto-profile exit pkg=$_ap prev=${_prev:-none}"
}

do_autocfg() {
    _state="$1"
    _poll="${2:-}"
    LP_ACTION_TAG="autocfg:$_state"
    case "$_state" in on|off) ;; *) lp_err "state must be on or off"; lp_finish; exit 1 ;; esac
    if [ -n "$_poll" ]; then
        case "$_poll" in *[!0-9]*) lp_err "poll interval must be 2-30 seconds"; lp_finish; exit 1 ;; esac
        if [ "$_poll" -lt 2 ] || [ "$_poll" -gt 30 ]; then
            lp_err "poll interval must be 2-30 seconds"
            lp_finish
            exit 1
        fi
        lp_cfg_set auto_poll "$_poll"
    fi
    if [ "$_state" = "on" ]; then
        lp_cfg_set auto_profile 1
        lp_cfg_del auto_last_fg
        ensure_daemon
        lp_ok "Auto Profile enabled (checks every $(lp_cfg_int auto_poll 5 2 30)s)"
    else
        lp_cfg_set auto_profile 0
        auto_exit_if_active
        lp_ok "Auto Profile disabled"
    fi
    lp_finish
}

# ---------------------------------------------------------------------------
# Network latency lab
# ---------------------------------------------------------------------------
do_netlab() {
    LP_ACTION_TAG="netlab"
    LP_ALLOW_EMPTY=1
    _json=""
    _sep=""
    _reachable=0
    for _pair in "Cloudflare:1.1.1.1" "Google:8.8.8.8" "Quad9:9.9.9.9" "AdGuard:94.140.14.14"; do
        _label="${_pair%%:*}"
        _host="${_pair#*:}"
        _ms=$(lp_ping_avg "$_host")
        if [ -n "$_ms" ]; then
            lp_ok "$_label $_host: ${_ms} ms"
            lp_latency_append "$_host" "$_ms"
            _reachable=$((_reachable + 1))
            _json="${_json}${_sep}{\"name\":\"$_label\",\"host\":\"$_host\",\"ms\":${_ms},\"ok\":true}"
        else
            lp_skip "$_label $_host unreachable"
            _json="${_json}${_sep}{\"name\":\"$_label\",\"host\":\"$_host\",\"ms\":null,\"ok\":false}"
        fi
        _sep=","
    done
    if [ "$_reachable" -eq 0 ]; then
        lp_err "latency test failed: no host responded"
    fi
    printf '{"netlab":[%s]}\n' "$_json"
    lp_finish
}

do_latency() {
    _n=$(wc -l < "$LP_LATENCY" 2>/dev/null | tr -d ' ')
    _start=$(( ${_n:-0} - 40 ))
    [ "$_start" -lt 1 ] && _start=1
    _sep=""
    printf '{"latency":['
    tail -n +"$_start" "$LP_LATENCY" 2>/dev/null | while IFS='|' read -r _t _h _m; do
        [ -n "$_t" ] || continue
        case "$_h" in ''|*[!A-Za-z0-9.-]*) continue ;; esac
        case "$_m" in ''|*[!0-9.]*) continue ;; esac
        printf '%s{"t":%s,"host":"%s","ms":%s}' "$_sep" "$_t" "$_h" "$_m"
        _sep=","
    done
    printf ']}\n'
}

# ---------------------------------------------------------------------------
# Battery / thermal history + thresholds
# ---------------------------------------------------------------------------
do_history() {
    _n=$(wc -l < "$LP_HISTORY" 2>/dev/null | tr -d ' ')
    _start=$(( ${_n:-0} - 119 ))
    [ "$_start" -lt 1 ] && _start=1
    _sep=""
    printf '{"history":['
    tail -n +"$_start" "$LP_HISTORY" 2>/dev/null | while IFS='|' read -r _t _temp _lvl _chg; do
        case "$_t" in ''|*[!0-9]*) continue ;; esac
        case "$_temp" in ''|*[!0-9]*) continue ;; esac
        case "$_lvl" in ''|*[!0-9]*) _lvl=0 ;; esac
        case "$_chg" in 1) _chg=1 ;; *) _chg=0 ;; esac
        printf '%s[%s,%s,%s,%s]' "$_sep" "$_t" "$_temp" "$_lvl" "$_chg"
        _sep=","
    done
    printf ']}\n'
}

do_guardcfg() {
    _warn="$1"
    _restore="$2"
    LP_ACTION_TAG="guardcfg:$_warn/$_restore"
    case "$_warn" in ''|*[!0-9]*) lp_err "warn threshold must be a number"; lp_finish; exit 1 ;; esac
    case "$_restore" in ''|*[!0-9]*) lp_err "restore threshold must be a number"; lp_finish; exit 1 ;; esac
    if [ "$_warn" -lt 38 ] || [ "$_warn" -gt 46 ]; then lp_err "warn threshold must be 38-46C"; lp_finish; exit 1; fi
    if [ "$_restore" -lt 40 ] || [ "$_restore" -gt 50 ]; then lp_err "restore threshold must be 40-50C"; lp_finish; exit 1; fi
    if [ "$_restore" -le "$_warn" ]; then lp_err "restore threshold must be above warn threshold"; lp_finish; exit 1; fi
    lp_cfg_set guard_warn "$_warn"
    lp_cfg_set guard_restore "$_restore"
    lp_ok "Thermal Guard thresholds saved: warn ${_warn}C, restore ${_restore}C"
    lp_finish
}

do_chargecfg() {
    _state="$1"
    _temp="${2:-}"
    LP_ACTION_TAG="chargecfg:$_state"
    case "$_state" in on|off) ;; *) lp_err "state must be on or off"; lp_finish; exit 1 ;; esac
    if [ -n "$_temp" ]; then
        case "$_temp" in *[!0-9]*) lp_err "charging threshold must be 36-48C"; lp_finish; exit 1 ;; esac
        if [ "$_temp" -lt 36 ] || [ "$_temp" -gt 48 ]; then
            lp_err "charging threshold must be 36-48C"
            lp_finish
            exit 1
        fi
        lp_cfg_set charging_warn "$_temp"
    fi
    if [ "$_state" = "on" ]; then
        lp_cfg_set charging_guard 1
        ensure_daemon
        lp_ok "Charging Guard enabled (warn at $(lp_cfg_int charging_warn 40 30 50)C while charging)"
    else
        lp_cfg_set charging_guard 0
        lp_ok "Charging Guard disabled"
    fi
    lp_finish
}

# ---------------------------------------------------------------------------
# Preset export / import
#   export -> single-line JSON
#   import-preset <base64 of LPX1 pipe-delimited lines>
# ---------------------------------------------------------------------------
do_export() {
    printf '{"type":"light-pulse-preset","version":1,"config":{'
    printf '"thermal_guard":%s,"guard_warn":%s,"guard_restore":%s,' \
        "$(lp_cfg_int thermal_guard 0 0 1)" "$(lp_cfg_int guard_warn 42 30 55)" "$(lp_cfg_int guard_restore 44 30 55)"
    printf '"charging_guard":%s,"charging_warn":%s,' \
        "$(lp_cfg_int charging_guard 0 0 1)" "$(lp_cfg_int charging_warn 40 30 55)"
    printf '"auto_profile":%s,"auto_poll":%s,"game_package":"%s"' \
        "$(lp_cfg_int auto_profile 0 0 1)" "$(lp_cfg_int auto_poll 5 2 30)" "$(lp_cfg_get game_package)"
    printf '},"games":['
    _sep=""
    while IFS="$LP_TAB" read -r _p _m _s _l; do
        [ -n "$_p" ] || continue
        lp_valid_pkg "$_p" || continue
        case "$_m" in standard|performance|battery) ;; *) _m=performance ;; esac
        case "$_s" in disable|0.5|0.6|0.7|0.8|0.9|1.0|1) ;; *) _s=0.8 ;; esac
        case "$_l" in 1|true) _l=1 ;; *) _l=0 ;; esac
        if [ "$_s" = "disable" ]; then _sjson='"disable"'; else _sjson="$_s"; fi
        printf '%s["%s","%s",%s,%s]' "$_sep" "$_p" "$_m" "$_sjson" "$_l"
        _sep=","
    done < "$LP_GAMES"
    printf '],"auto":['
    _sep=""
    while IFS= read -r _p; do
        lp_valid_pkg "$_p" || continue
        printf '%s"%s"' "$_sep" "$_p"
        _sep=","
    done < "$LP_AUTO"
    printf '],"freeze":['
    _sep=""
    while IFS= read -r _p; do
        lp_valid_pkg "$_p" || continue
        printf '%s"%s"' "$_sep" "$_p"
        _sep=","
    done < "$LP_FREEZE"
    printf ']}\n'
}

do_import() {
    _b64="$1"
    LP_ACTION_TAG="import-preset"
    case "$_b64" in
        ''|*[!A-Za-z0-9+/=]*)
            lp_err "invalid preset data"
            lp_finish
            exit 1
            ;;
    esac
    _imp_tmp="$LP_STATE/import.tmp"
    printf '%s' "$_b64" | base64 -d > "$_imp_tmp" 2>/dev/null
    if ! head -n 1 "$_imp_tmp" 2>/dev/null | grep -qx 'LPX1'; then
        rm -f "$_imp_tmp" 2>/dev/null
        lp_err "preset format not recognised"
        lp_finish
        exit 1
    fi
    _games="$LP_STATE/import.games"
    _auto="$LP_STATE/import.auto"
    _freeze="$LP_STATE/import.freeze"
    : > "$_games"; : > "$_auto"; : > "$_freeze"
    _n=0
    while IFS='|' read -r _kind _a _b _c _d || [ -n "$_kind" ]; do
        case "$_kind" in
            cfg)
                _val="$_b"
                case "$_a" in
                    thermal_guard|charging_guard|auto_profile)
                        case "$_val" in 0|1) lp_cfg_set "$_a" "$_val"; _n=$((_n + 1)) ;; esac ;;
                    guard_warn|charging_warn)
                        case "$_val" in ''|*[!0-9]*) ;; *) if [ "$_val" -ge 30 ] && [ "$_val" -le 55 ]; then lp_cfg_set "$_a" "$_val"; _n=$((_n + 1)); fi ;; esac ;;
                    guard_restore)
                        case "$_val" in ''|*[!0-9]*) ;; *) if [ "$_val" -ge 30 ] && [ "$_val" -le 55 ]; then lp_cfg_set "$_a" "$_val"; _n=$((_n + 1)); fi ;; esac ;;
                    auto_poll)
                        case "$_val" in ''|*[!0-9]*) ;; *) if [ "$_val" -ge 2 ] && [ "$_val" -le 30 ]; then lp_cfg_set "$_a" "$_val"; _n=$((_n + 1)); fi ;; esac ;;
                    game_package)
                        if lp_valid_pkg "$_val"; then lp_cfg_set game_package "$_val"; _n=$((_n + 1)); fi ;;
                esac
                ;;
            game)
                if lp_valid_pkg "$_a"; then
                    case "$_b" in standard|performance|battery) ;; *) _b=performance ;; esac
                    case "$_c" in disable|0.5|0.6|0.7|0.8|0.9|1.0|1) ;; *) _c=0.8 ;; esac
                    case "$_d" in 1|true) _d=1 ;; *) _d=0 ;; esac
                    printf '%s\t%s\t%s\t%s\n' "$_a" "$_b" "$_c" "$_d" >> "$_games"
                    _n=$((_n + 1))
                fi
                ;;
            auto)
                if lp_valid_pkg "$_a"; then printf '%s\n' "$_a" >> "$_auto"; _n=$((_n + 1)); fi ;;
            freeze)
                if lp_valid_pkg "$_a"; then printf '%s\n' "$_a" >> "$_freeze"; _n=$((_n + 1)); fi ;;
        esac
    done < "$_imp_tmp"
    sort -u "$_auto" > "$_auto.u" 2>/dev/null && mv "$_auto.u" "$_auto" 2>/dev/null
    sort -u "$_freeze" > "$_freeze.u" 2>/dev/null && mv "$_freeze.u" "$_freeze" 2>/dev/null
    mv "$_games" "$LP_GAMES" 2>/dev/null
    mv "$_auto" "$LP_AUTO" 2>/dev/null
    mv "$_freeze" "$LP_FREEZE" 2>/dev/null
    rm -f "$_imp_tmp" "$_games.u" "$_auto.u" "$_freeze.u" 2>/dev/null
    if [ "$_n" -gt 0 ]; then
        lp_ok "preset imported: $_n item(s) restored"
        ensure_daemon
    else
        lp_err "preset contained no valid items"
    fi
    lp_finish
}

# ---------------------------------------------------------------------------
# Background daemon (single loop: thermal guard + charging guard + auto profile
# + 60s battery/thermal history sampling)
# ---------------------------------------------------------------------------
daemon_running() {
    [ -f "$LP_DAEMON_PID" ] || return 1
    _pid=$(cat "$LP_DAEMON_PID" 2>/dev/null | tr -d '\r\n')
    [ -n "$_pid" ] || return 1
    kill -0 "$_pid" 2>/dev/null
}

start_daemon() {
    daemon_running && return 0
    _old=$(cat "$LP_DAEMON_PID" 2>/dev/null | tr -d '\r\n')
    if [ -n "$_old" ]; then kill "$_old" 2>/dev/null; fi
    rm -f "$LP_DAEMON_PID" 2>/dev/null
    if command -v setsid >/dev/null 2>&1; then
        setsid sh "$MODDIR/scripts/engine.sh" daemon-loop >/dev/null 2>&1 < /dev/null &
    else
        sh "$MODDIR/scripts/engine.sh" daemon-loop >/dev/null 2>&1 < /dev/null &
    fi
    _i=0
    while [ "$_i" -lt 10 ]; do
        daemon_running && return 0
        sleep 0.2 2>/dev/null || sleep 1
        _i=$((_i + 1))
    done
    return 0
}

stop_daemon() {
    if daemon_running; then
        kill "$(cat "$LP_DAEMON_PID" 2>/dev/null | tr -d '\r\n')" 2>/dev/null
    fi
    rm -f "$LP_DAEMON_PID" 2>/dev/null
}

ensure_daemon() {
    if [ "$(lp_cfg_get daemon_enabled)" != "0" ]; then
        lp_cfg_set daemon_enabled 1
        start_daemon
    fi
}

daemon_loop() {
    printf '%s\n' "$$" > "$LP_DAEMON_PID"
    _dl_warned=0
    _dl_tripped=0
    _dl_chg_armed=1
    _dl_last_auto=0
    while [ -d "$LP_STATE" ]; do
        _dl_now=$(date +%s 2>/dev/null)
        [ -n "$_dl_now" ] || _dl_now=0

        # --- history sample (internally throttled to once a minute) --------
        lp_history_sample

        # --- read battery only when a guard needs it ------------------------
        _dl_t=""
        _dl_chg=""
        if [ "$(lp_cfg_get thermal_guard)" = "1" ] || [ "$(lp_cfg_get charging_guard)" = "1" ]; then
            _dl_t=$(lp_temp)
            _dl_chg=$(lp_charging)
        fi

        # --- thermal guard --------------------------------------------------
        if [ "$(lp_cfg_get thermal_guard)" = "1" ] && [ -n "$_dl_t" ]; then
            _dl_gw=$(lp_cfg_int guard_warn 42 30 48)
            _dl_gr=$(lp_cfg_int guard_restore 44 35 52)
            if [ "$_dl_t" -ge "$_dl_gr" ] && [ "$_dl_tripped" = "0" ] 2>/dev/null; then
                lp_restore_all >/dev/null 2>&1
                lp_cfg_set active_profile none
                lp_cfg_set fixedperf false
                lp_cfg_del auto_active_pkg
                _dl_tripped=1
                _dl_warned=1
                lp_event "Thermal Guard restored all tweaks at ${_dl_t}C (limit ${_dl_gr}C)"
                lp_log "thermal_guard triggered temp=$_dl_t restored"
                lp_notify "Thermal Guard: ${_dl_t}C detected. All tweaks were restored automatically." "LIGHT Pulse"
            elif [ "$_dl_t" -ge "$_dl_gw" ] && [ "$_dl_warned" = "0" ] 2>/dev/null; then
                _dl_warned=1
                lp_event "Thermal warning: battery at ${_dl_t}C (warn ${_dl_gw}C)"
                lp_notify "Battery temperature is ${_dl_t}C. Consider cooling down the device." "LIGHT Pulse"
            fi
            if [ "$_dl_tripped" = "1" ] && [ "$_dl_t" -le $((_dl_gr - 2)) ] 2>/dev/null; then _dl_tripped=0; fi
            if [ "$_dl_warned" = "1" ] && [ "$_dl_t" -le $((_dl_gw - 2)) ] 2>/dev/null && [ "$_dl_tripped" = "0" ]; then _dl_warned=0; fi
        else
            _dl_warned=0
            _dl_tripped=0
        fi

        # --- charging guard -------------------------------------------------
        if [ "$(lp_cfg_get charging_guard)" = "1" ] && [ "$_dl_chg" = "1" ] && [ -n "$_dl_t" ]; then
            _dl_cw=$(lp_cfg_int charging_warn 40 30 50)
            if [ "$_dl_t" -ge "$_dl_cw" ] && [ "$_dl_chg_armed" = "1" ] 2>/dev/null; then
                _dl_chg_armed=0
                lp_event "Charging Guard: battery at ${_dl_t}C while charging (limit ${_dl_cw}C)"
                lp_log "charging_guard warning temp=$_dl_t"
                lp_notify "Charging Guard: battery is ${_dl_t}C while charging. Unplug or cool down the device." "LIGHT Pulse"
            fi
            if [ "$_dl_t" -le $((_dl_cw - 2)) ] 2>/dev/null; then _dl_chg_armed=1; fi
        else
            _dl_chg_armed=1
        fi

        # --- auto profile per app ------------------------------------------
        if [ "$(lp_cfg_get auto_profile)" = "1" ]; then
            _dl_poll=$(lp_cfg_int auto_poll 5 2 30)
            if [ $((_dl_now - _dl_last_auto)) -ge "$_dl_poll" ] 2>/dev/null; then
                _dl_last_auto=$_dl_now
                _dl_fg=$(lp_foreground_pkg)
                if [ -n "$_dl_fg" ]; then
                    _dl_lastfg=$(lp_cfg_get auto_last_fg)
                    _dl_activepkg=$(lp_cfg_get auto_active_pkg)
                    if [ -n "$_dl_activepkg" ]; then
                        if [ "$_dl_fg" != "$_dl_activepkg" ]; then
                            _dl_prev=$(lp_cfg_get auto_prev)
                            lp_restore_all >/dev/null 2>&1
                            lp_cfg_del auto_active_pkg
                            lp_cfg_del auto_last_fg
                            case "$_dl_prev" in
                                daily) apply_daily >/dev/null 2>&1 ;;
                                *) lp_cfg_set active_profile none ;;
                            esac
                            lp_event "Auto Profile: left $_dl_activepkg, restored (${_dl_prev:-none})"
                            lp_log "auto-profile exit pkg=$_dl_activepkg prev=${_dl_prev:-none}"
                        fi
                    elif [ "$_dl_fg" != "$_dl_lastfg" ] && grep -qxF "$_dl_fg" "$LP_AUTO" 2>/dev/null; then
                        _dl_prev=$(lp_cfg_get active_profile)
                        [ -n "$_dl_prev" ] || _dl_prev=none
                        if [ "$_dl_prev" = "gaming" ] || [ -s "$LP_JOURNAL" ]; then
                            lp_restore_all >/dev/null 2>&1
                        fi
                        lp_cfg_set auto_prev "$_dl_prev"
                        lp_cfg_set auto_active_pkg "$_dl_fg"
                        lp_cfg_set auto_last_fg "$_dl_fg"
                        apply_gaming "$_dl_fg" >/dev/null 2>&1
                        lp_event "Auto Profile: entered $_dl_fg, Gaming applied"
                        lp_log "auto-profile enter pkg=$_dl_fg prev=$_dl_prev"
                    elif [ "$_dl_fg" != "$_dl_lastfg" ]; then
                        lp_cfg_set auto_last_fg "$_dl_fg"
                    fi
                fi
            fi
        fi

        # --- sleep (4s ticks keep guard responsive) -------------------------
        sleep 4
    done
    rm -f "$LP_DAEMON_PID" 2>/dev/null
    exit 0
}

do_daemon_boot() {
    lp_cfg_set daemon_enabled 1
    start_daemon
    lp_history_sample
    exit 0
}

do_sample() {
    lp_history_sample
    printf '[OK] history sample recorded\n::result:ok\n'
}

do_history_clear() {
    : > "$LP_HISTORY"
    : > "$LP_LATENCY"
    rm -f "$LP_STATE/.hist_last" 2>/dev/null
    lp_ok "history cleared"
    lp_finish
}
