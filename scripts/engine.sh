#!/system/bin/sh
# =============================================================================
# LIGHT Pulse - engine
# Verbs: status toggles apply restore toggle anim set-game dns ping guard
#        reapply log events games game-set game-del lists freeze-add freeze-del
#        auto-add auto-del autocfg netlab latency history history-clear guardcfg
#        chargecfg export-preset import-preset daemon-boot daemon-loop sample
# =============================================================================

MODDIR=$(cd "${0%/*}/.." 2>/dev/null && pwd)
. "$MODDIR/scripts/core.sh"
lp_boot
if [ -f "$MODDIR/scripts/features.sh" ]; then
    . "$MODDIR/scripts/features.sh"
fi

# ---------------------------------------------------------------------------
# Profiles
# ---------------------------------------------------------------------------
apply_gaming() {
    _pkg="${1:-$(lp_cfg_get game_package)}"
    lp_info "Applying Gaming profile"
    _as=$(lp_cfg_get anim_scale)
    case "$_as" in ''|*[!0-9.]*) _as=0.5 ;; esac
    lp_set global window_animation_scale "$_as"
    lp_set global transition_animation_scale "$_as"
    lp_set global animator_duration_scale "$_as"
    lp_set global heads_up_notifications_enabled 0
    lp_set global low_power 0
    lp_fixed_perf true
    lp_dnd_apply on
    lp_game_preset "$_pkg"
    lp_game_apply "$_pkg" "$G_MODE" "$G_SCALE"
    if [ "$G_LOCK" = "1" ]; then
        lp_lock60_apply
    fi
    lp_set global wifi_scan_throttle_enabled 0
    if cmd wifi force-low-latency-mode enabled >/dev/null 2>&1; then
        lp_journal_add meta wifi-low-latency "-" "disabled"
        lp_ok "Wi-Fi low-latency mode -> enabled"
    else
        lp_skip "Wi-Fi low-latency command unsupported on this ROM"
    fi
    if lp_root; then
        if grep -qw bbr /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null; then
            lp_sys_write /proc/sys/net/ipv4/tcp_congestion_control bbr "TCP congestion control"
        else
            lp_info "TCP BBR not available on this kernel"
        fi
        lp_sys_write /proc/sys/vm/swappiness 10 "vm.swappiness"
        lp_sys_write /proc/sys/vm/vfs_cache_pressure 50 "vm.vfs_cache_pressure"
    else
        lp_info "root-only kernel tweaks skipped (shell mode)"
    fi
    freeze_apply "$_pkg"
    if am kill-all >/dev/null 2>&1; then
        lp_info "background processes cleared"
    fi
    lp_cfg_set active_profile gaming
    lp_log "profile=gaming game=${_pkg:-none} mode=$G_MODE scale=$G_SCALE lock60=$G_LOCK"
}

apply_daily() {
    lp_info "Applying Daily profile"
    _as=$(lp_cfg_get anim_scale)
    case "$_as" in ''|*[!0-9.]*) _as=0.5 ;; esac
    lp_set global window_animation_scale "$_as"
    lp_set global transition_animation_scale "$_as"
    lp_set global animator_duration_scale "$_as"
    lp_set global heads_up_notifications_enabled 1
    lp_set global low_power 1
    lp_fixed_perf false
    lp_dnd_apply off
    if pm trim-caches 999G >/dev/null 2>&1; then
        lp_ok "cached data trimmed"
    else
        lp_skip "pm trim-caches unavailable"
    fi
    lp_cfg_set active_profile daily
    lp_log "profile=daily"
}

do_apply() {
    _target="$1"
    _pkg="$2"
    case "$_target" in
        gaming|daily) ;;
        *) lp_err "profile must be gaming or daily"; lp_finish; exit 1 ;;
    esac
    _cur=$(lp_cfg_get active_profile)
    [ -n "$_cur" ] || _cur=none
    lp_cfg_del auto_active_pkg
    lp_cfg_set auto_last_fg "$(lp_foreground_pkg)"
    if [ -s "$LP_JOURNAL" ] && [ "$_cur" != "$_target" ]; then
        lp_info "Restoring previous state ($_cur) before switching to $_target"
        lp_restore_all
    fi
    LP_ACTION_TAG="apply:$_target"
    case "$_target" in
        gaming) apply_gaming "$_pkg" ;;
        daily)  apply_daily ;;
    esac
    ensure_daemon
    lp_finish
}

do_restore() {
    LP_ACTION_TAG="restore"
    lp_info "Restoring all saved changes"
    lp_restore_all
    lp_cfg_set active_profile none
    lp_cfg_set fixedperf false
    lp_cfg_del auto_active_pkg
    lp_cfg_set auto_last_fg "$(lp_foreground_pkg)"
    lp_log "profile=none restored"
    lp_finish
}

do_reapply() {
    _cur=$(lp_cfg_get active_profile)
    case "$_cur" in
        gaming) apply_gaming ;;
        daily)  apply_daily ;;
        *) return 0 ;;
    esac
    lp_finish >/dev/null
}

# ---------------------------------------------------------------------------
# Quick toggles + animation scale slider
# ---------------------------------------------------------------------------
do_toggle() {
    _name="$1"
    _state="$2"
    case "$_state" in on|off) ;; *) lp_err "state must be on or off"; lp_finish; exit 1 ;; esac
    LP_ACTION_TAG="toggle:$_name=$_state"
    case "$_name" in
        anim)
            _v=1.0
            [ "$_state" = "on" ] && _v=0.5
            lp_set global window_animation_scale "$_v"
            lp_set global transition_animation_scale "$_v"
            lp_set global animator_duration_scale "$_v"
            lp_cfg_set anim_scale "$_v"
            ;;
        headsup)
            _v=1
            [ "$_state" = "off" ] && _v=0
            lp_set global heads_up_notifications_enabled "$_v"
            ;;
        battery)
            _v=1
            [ "$_state" = "off" ] && _v=0
            lp_set global low_power "$_v"
            ;;
        dnd)
            lp_dnd_apply "$_state"
            ;;
        fixedperf)
            _v=false
            [ "$_state" = "on" ] && _v=true
            lp_fixed_perf "$_v"
            ;;
        lock60)
            if [ "$_state" = "on" ]; then
                lp_lock60_apply
            else
                lp_lock60_clear
            fi
            ;;
        *)
            lp_err "unknown toggle: $_name"
            ;;
    esac
    lp_finish
}

do_anim() {
    _raw="$1"
    LP_ACTION_TAG="anim:$_raw"
    case "$_raw" in
        ''|*[!0-9.]*|*.*.*) lp_err "animation scale must be 0.25-1.0"; lp_finish; exit 1 ;;
    esac
    _v=$(awk -v x="$_raw" 'BEGIN { if (x + 0 < 0.25 || x + 0 > 1.0) exit 1; printf "%.2f", x + 0 }') || {
        lp_err "animation scale must be 0.25-1.0"
        lp_finish
        exit 1
    }
    _v=$(printf '%s' "$_v" | sed 's/0$//')
    [ "$_v" = "1." ] && _v="1.0"
    lp_set global window_animation_scale "$_v"
    lp_set global transition_animation_scale "$_v"
    lp_set global animator_duration_scale "$_v"
    lp_cfg_set anim_scale "$_v"
    lp_log "anim_scale=$_v"
    lp_finish
}

# ---------------------------------------------------------------------------
# Target game
# ---------------------------------------------------------------------------
do_set_game() {
    _pkg="$1"
    LP_ACTION_TAG="set-game"
    case "$_pkg" in
        none|-|'')
            lp_cfg_set game_package ""
            lp_ok "target game cleared"
            lp_finish
            exit 0
            ;;
    esac
    if ! lp_valid_pkg "$_pkg"; then
        lp_err "invalid package name"
        lp_finish
        exit 1
    fi
    lp_cfg_set game_package "$_pkg"
    lp_ok "target game saved: $_pkg (re-apply Gaming to use it)"
    lp_finish
}

# ---------------------------------------------------------------------------
# Smart DNS
# ---------------------------------------------------------------------------
do_dns() {
    _mode="$1"
    _host="$2"
    LP_ACTION_TAG="dns:$_mode"
    case "$_mode" in
        off)
            lp_set global private_dns_mode off
            ;;
        auto)
            lp_set global private_dns_mode opportunistic
            ;;
        adguard)
            lp_set global private_dns_specifier dns.adguard-dns.com
            lp_set global private_dns_mode hostname
            ;;
        cloudflare)
            lp_set global private_dns_specifier one.one.one.one
            lp_set global private_dns_mode hostname
            ;;
        custom)
            case "$_host" in
                ''|*[!A-Za-z0-9.-]*|.*|-*|*..*)
                    lp_err "invalid DNS hostname"
                    lp_finish
                    exit 1
                    ;;
            esac
            lp_set global private_dns_specifier "$_host"
            lp_set global private_dns_mode hostname
            ;;
        *)
            lp_err "unknown DNS mode: $_mode"
            ;;
    esac
    lp_finish
}

do_ping() {
    _host="${1:-1.1.1.1}"
    LP_ACTION_TAG="ping:$_host"
    case "$_host" in
        ''|*[!A-Za-z0-9.-]*)
            lp_err "invalid host"
            lp_finish
            exit 1
            ;;
    esac
    _ms=$(lp_ping_avg "$_host")
    if [ -n "$_ms" ]; then
        lp_ok "ping $_host reachable (${_ms} ms)"
        lp_latency_append "$_host" "$_ms"
    else
        lp_err "ping $_host failed"
    fi
    lp_finish
}

# ---------------------------------------------------------------------------
# Thermal Guard toggle (daemon holds the loop)
# ---------------------------------------------------------------------------
do_guard() {
    _want="$1"
    LP_ACTION_TAG="guard:$_want"
    case "$_want" in
        on)
            lp_cfg_set thermal_guard 1
            ensure_daemon
            lp_ok "Thermal Guard enabled (warn $(lp_cfg_int guard_warn 42 30 48)C, restore $(lp_cfg_int guard_restore 44 35 52)C)"
            ;;
        off)
            lp_cfg_set thermal_guard 0
            lp_ok "Thermal Guard disabled"
            ;;
        *)
            lp_err "guard state must be on or off"
            ;;
    esac
    lp_finish
}

# ---------------------------------------------------------------------------
# JSON status / toggle states (read by the WebUI)
# ---------------------------------------------------------------------------
json_escape() {
    printf '%s' "$1" | tr -d '"\\\r\n'
}

do_status() {
    _uid=$(lp_uid)
    [ -n "$_uid" ] || _uid=2000
    _mode=shell
    [ "$_uid" = "0" ] && _mode=root
    _ver=$(json_escape "$(lp_version)")
    _api=$(lp_api)
    _temp=$(lp_temp)
    _level=$(lp_level)
    _rf=$(lp_ram_free)
    _rt=$(lp_ram_total)
    _active=$(lp_cfg_get active_profile)
    [ -n "$_active" ] || _active=none
    _guard=false
    [ "$(lp_cfg_get thermal_guard)" = "1" ] && _guard=true
    _auto=false
    [ "$(lp_cfg_get auto_profile)" = "1" ] && _auto=true
    _chg_guard=false
    [ "$(lp_cfg_get charging_guard)" = "1" ] && _chg_guard=true
    _chg=false
    [ "$(lp_charging)" = "1" ] && _chg=true
    _daemon=false
    daemon_running && _daemon=true
    _as=$(lp_get global animator_duration_scale)
    case "$_as" in ''|null|*[!0-9.]*) _as=$(lp_cfg_get anim_scale) ;; esac
    case "$_as" in ''|null|*[!0-9.]*) _as=1.0 ;; esac
    _game=$(json_escape "$(lp_cfg_get game_package)")
    _auto_pkg=$(json_escape "$(lp_cfg_get auto_active_pkg)")
    printf '{"ok":true,"mode":"%s","version":"%s","uid":%s,"api":%s,"temp":%s,"level":%s,"ramFree":%s,"ramTotal":%s,"active":"%s","guard":%s,"game":"%s","charging":%s,"auto":%s,"autoActive":"%s","autoPoll":%s,"animScale":%s,"guardWarn":%s,"guardRestore":%s,"chargingGuard":%s,"chargingWarn":%s,"daemon":%s}\n' \
        "$_mode" "$_ver" "$_uid" "${_api:-0}" "${_temp:-0}" "${_level:-0}" "${_rf:-0}" "${_rt:-0}" "$_active" "$_guard" "$_game" \
        "$_chg" "$_auto" "$_auto_pkg" "$(lp_cfg_int auto_poll 5 2 30)" "$_as" \
        "$(lp_cfg_int guard_warn 42 30 55)" "$(lp_cfg_int guard_restore 44 30 55)" \
        "$_chg_guard" "$(lp_cfg_int charging_warn 40 30 55)" "$_daemon"
}

do_toggles() {
    _anim=$(lp_get global animator_duration_scale)
    _heads=$(lp_get global heads_up_notifications_enabled)
    _zen=$(lp_get global zen_mode)
    _low=$(lp_get global low_power)
    _dns_mode=$(lp_get global private_dns_mode)
    _dns_host=$(lp_get global private_dns_specifier)

    _anim_on=false
    case "$_anim" in ''|null|1|1.0|1.00) ;; *) _anim_on=true ;; esac
    _heads_on=false
    [ "$_heads" = "1" ] && _heads_on=true
    _dnd_on=false
    case "$_zen" in ''|null|0) ;; *) _dnd_on=true ;; esac
    _batt_on=false
    [ "$_low" = "1" ] && _batt_on=true
    _fixed_on=false
    [ "$(lp_cfg_get fixedperf)" = "true" ] && _fixed_on=true
    _peak=$(lp_get system peak_refresh_rate)
    _min=$(lp_get system min_refresh_rate)
    _lock60=false
    case "$_peak" in 60|60.0) _lock60=true ;; esac
    case "$_min" in 60|60.0) _lock60=true ;; esac
    [ -n "$_dns_mode" ] || _dns_mode=off
    [ "$_dns_mode" = "null" ] && _dns_mode=off

    printf '{"anim":%s,"headsup":%s,"dnd":%s,"battery":%s,"fixedperf":%s,"lock60":%s,"dnsMode":"%s","dnsHost":"%s"}\n' \
        "$_anim_on" "$_heads_on" "$_dnd_on" "$_batt_on" "$_fixed_on" "$_lock60" "$(json_escape "$_dns_mode")" "$(json_escape "$_dns_host")"
}

# ---------------------------------------------------------------------------
# Dispatch
# ---------------------------------------------------------------------------
case "$1" in
    status)        do_status ;;
    toggles)       do_toggles ;;
    apply)         do_apply "$2" "$3" ;;
    restore)       do_restore ;;
    toggle)        do_toggle "$2" "$3" ;;
    anim)          do_anim "$2" ;;
    set-game)      do_set_game "$2" ;;
    dns)           do_dns "$2" "$3" ;;
    ping)          do_ping "$2" ;;
    guard)         do_guard "$2" ;;
    games)         do_games ;;
    game-set)      do_game_set "$2" "$3" "$4" "$5" ;;
    game-del)      do_game_del "$2" ;;
    lists)         do_lists ;;
    freeze-add)    do_freeze_add "$2" ;;
    freeze-del)    do_freeze_del "$2" ;;
    auto-add)      do_auto_add "$2" ;;
    auto-del)      do_auto_del "$2" ;;
    autocfg)       do_autocfg "$2" "$3" ;;
    netlab)        do_netlab ;;
    latency)       do_latency ;;
    history)       do_history ;;
    history-clear) do_history_clear ;;
    guardcfg)      do_guardcfg "$2" "$3" ;;
    chargecfg)     do_chargecfg "$2" "$3" ;;
    export-preset) do_export ;;
    import-preset) do_import "$2" ;;
    daemon-boot)   do_daemon_boot ;;
    daemon-loop|guard-loop) daemon_loop ;;
    sample)        do_sample ;;
    reapply)       do_reapply ;;
    log)           tail -n 80 "$LP_ACTIVITY" 2>/dev/null ;;
    events)        tail -n 40 "$LP_EVENTS" 2>/dev/null ;;
    *)
        printf '[ERR] unknown command: %s\n::result:fail\n' "$1"
        ;;
esac
