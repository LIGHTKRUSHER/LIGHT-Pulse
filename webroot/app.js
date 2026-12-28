/* LIGHT Pulse WebUI - state, actions, rendering */
(function () {
  'use strict';
  var LP = window.LP;
  var t = LP.t, $ = LP.$, $all = LP.$all, esc = LP.escapeHtml, norm = LP.norm;
  var engine = LP.engine, parseJsonLine = LP.parseJsonLine;

  var acting = false;
  var refreshBusy = false;
  var toastTimer = null;
  var status = {};
  var presets = [];
  var lists = { auto: [], freeze: [] };
  var apps = null;
  var lastExport = '';
  var ed = { pkg: null, mode: 'performance' };

  function activeTab() {
    var s = document.querySelector('.tab.active');
    return s ? s.id.replace('tab-', '') : 'home';
  }
  function isInfoTabActive() { return activeTab() === 'info'; }
  function setBusy(on) {
    var bar = $('#busyBar');
    if (bar) bar.classList.toggle('active', !!on);
  }
  function toast(msg, kind) {
    var el = $('#toast');
    if (!el) return;
    el.textContent = msg;
    el.className = 'toast show' + (kind ? ' ' + kind : '');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { el.classList.remove('show'); }, 2400);
  }
  function resultKind(res) { return res === 'ok' ? 'ok' : res === 'partial' ? 'warn' : 'err'; }

  function openSheet(title, out, result, showActions) {
    $('#sheetTitle').textContent = title || t('outputTitle');
    $('#sheetOut').textContent = out && String(out).trim() ? String(out).trim() : '(no output)';
    var badge = $('#sheetBadge');
    badge.className = 'sheet-badge ' + (result || '');
    badge.textContent = result === 'ok' ? 'OK' : result === 'partial' ? 'PARTIAL' : result === 'fail' ? 'FAILED' : '';
    $('#sheetActions').classList.toggle('hidden', !showActions);
    $('#sheet').classList.remove('hidden');
    $('#sheetBackdrop').classList.remove('hidden');
  }
  function closeSheet() {
    $('#sheet').classList.add('hidden');
    $('#sheetBackdrop').classList.add('hidden');
  }
  function setSwitch(el, on) {
    if (el) el.setAttribute('aria-checked', on ? 'true' : 'false');
  }
  function getSwitch(el) { return el && el.getAttribute('aria-checked') === 'true'; }

  // -------------------------------------------------------------------------
  // Action runner
  // -------------------------------------------------------------------------
  function doExec(args) {
    if (acting) return Promise.resolve(null);
    acting = true;
    setBusy(true);
    return engine(args).then(function (res) {
      var out = norm(res.stdout);
      if (res.stderr && norm(res.stderr).trim()) {
        out += (out && out.slice(-1) !== '\n' ? '\n' : '') + norm(res.stderr);
      }
      var m = /::result:(\w+)/.exec(out);
      var result = m ? m[1] : (res.errno === 0 ? 'ok' : 'fail');
      var clean = out.replace(/^::result:.*$/gm, '').replace(/^\{"netlab":.*$/gm, '').trim();
      return { result: result, clean: clean, raw: out };
    }).catch(function (e) {
      return { result: 'fail', clean: String(e), raw: String(e) };
    });
  }
  function finishExec() { acting = false; setBusy(false); }

  function runAction(args, title) {
    return doExec(args).then(function (r) {
      if (!r) return null;
      openSheet(title, r.clean, r.result);
      toast(r.result === 'ok' ? t('done') : r.result === 'partial' ? t('partial') : t('failed'), resultKind(r.result));
      finishExec();
      return refreshAfter().then(function () { return r.result; });
    });
  }
  function runSilent(args, title, okMsg) {
    return doExec(args).then(function (r) {
      if (!r) return null;
      if (r.result === 'ok') {
        toast(okMsg || t('saved'), 'ok');
      } else {
        if (r.clean) openSheet(title, r.clean, r.result);
        toast(r.result === 'partial' ? t('partial') : t('failed'), resultKind(r.result));
      }
      finishExec();
      return refreshAfter().then(function () { return r.result; });
    });
  }

  // -------------------------------------------------------------------------
  // Status rendering
  // -------------------------------------------------------------------------
  function renderStatus(s) {
    if (!s) return;
    status = s;
    window.__lpStatus = s;
    var isRoot = s.mode === 'root';
    var modePill = $('#modePill');
    modePill.className = 'pill ' + (isRoot ? 'root' : 'shell');
    modePill.title = isRoot ? t('rootHint') : t('shellHint');
    $('#modeText').textContent = isRoot ? t('rootMode') : t('shellMode');

    $('#mTemp').textContent = (s.temp != null ? s.temp : '--') + '°C';
    $('#mLevel').textContent = (s.level != null ? s.level : '--') + '%';
    var ram = Number(s.ramFree) || 0;
    $('#mRam').textContent = ram >= 1024 ? (ram / 1024).toFixed(1) + ' GB' : ram + ' MB';
    $('#mActive').textContent = s.active === 'gaming' ? t('activeGaming') : s.active === 'daily' ? t('activeDaily') : t('activeNone');

    $('#cardGaming').classList.toggle('active', s.active === 'gaming');
    $('#cardDaily').classList.toggle('active', s.active === 'daily');
    setSwitch($('#swGuard'), !!s.guard);
    setSwitch($('#swAuto'), !!s.auto);
    setSwitch($('#swCharge'), !!s.chargingGuard);
    $('#guardDesc').textContent = t('thermalFmt').replace('{w}', s.guardWarn).replace('{r}', s.guardRestore);
    if (s.version && $('#infoVersion')) $('#infoVersion').textContent = s.version;
    $('#infoMode').textContent = isRoot ? 'Root' : 'Shell (AxManager / Shizuku)';
    $('#infoApi').textContent = s.api ? String(s.api) : '--';
    $('#infoDaemon').textContent = s.daemon ? t('daemonOn') : t('daemonOff');
    $('#chargeChip').classList.toggle('hidden', !s.charging);

    syncSlider('#rngAnim', s.animScale, '#lblAnim', Number(s.animScale || 0).toFixed(2) + 'x');
    syncSlider('#rngWarn', s.guardWarn, '#lblWarn', s.guardWarn + '°C');
    syncSlider('#rngRestore', s.guardRestore, '#lblRestore', s.guardRestore + '°C');
    syncSlider('#rngChargeTemp', s.chargingWarn, '#lblChargeTemp', s.chargingWarn + '°C');
    syncSlider('#rngPoll', s.autoPoll, '#lblPoll', s.autoPoll + 's');

    syncGameSelect();
    if (activeTab() === 'gaming') renderLists();
  }

  function syncSlider(sel, val, lblSel, text) {
    var el = $(sel);
    if (el && document.activeElement !== el && val != null) el.value = val;
    var lbl = $(lblSel);
    if (lbl) lbl.textContent = text;
  }

  function syncGameSelect() {
    var sel = $('#gameSelect');
    if (!sel) return;
    var want = status.game || 'none';
    var found = false;
    for (var i = 0; i < sel.options.length; i++) {
      if (sel.options[i].value === want) { found = true; break; }
    }
    if (!found && want !== 'none') {
      var o = document.createElement('option');
      o.value = want;
      o.textContent = LP.getAppLabel(want) + '  ·  ' + want;
      sel.appendChild(o);
    }
    sel.value = want;
  }

  function populateGameSelect() {
    var sel = $('#gameSelect');
    if (!sel || !apps) return;
    sel.innerHTML = '';
    var none = document.createElement('option');
    none.value = 'none';
    none.textContent = t('noGame');
    sel.appendChild(none);
    for (var i = 0; i < apps.length; i++) {
      var o = document.createElement('option');
      o.value = apps[i].pkg;
      o.textContent = apps[i].label + '  ·  ' + apps[i].pkg;
      sel.appendChild(o);
    }
    sel.disabled = false;
    syncGameSelect();
  }

  function renderToggles(tg) {
    if (!tg) return;
    for (var key in tg) {
      if (!Object.prototype.hasOwnProperty.call(tg, key)) continue;
      var sw = document.querySelector('.switch[data-toggle="' + key + '"]');
      if (sw) setSwitch(sw, !!tg[key]);
    }
    renderDns(tg);
  }

  var DNS_ITEMS = [
    { id: 'off', icon: 'i-x', nameKey: 'dnsOff', subKey: 'dnsOffDesc' },
    { id: 'auto', icon: 'i-refresh', nameKey: 'dnsAuto', subKey: 'dnsAutoDesc' },
    { id: 'adguard', icon: 'i-shield', nameKey: 'dnsAdguard', subKey: 'dnsAdguardDesc' },
    { id: 'cloudflare', icon: 'i-globe', nameKey: 'dnsCloudflare', subKey: 'dnsCloudflareDesc' },
    { id: 'custom', icon: 'i-sliders', nameKey: 'dnsCustom', subKey: 'dnsCustomDesc' }
  ];
  var TOGGLE_DEFS = [
    { key: 'anim', icon: 'i-zap', cls: 'amber', titleKey: 'tAnim', descKey: 'tAnimDesc' },
    { key: 'headsup', icon: 'i-bell', cls: 'cyan', titleKey: 'tHeads', descKey: 'tHeadsDesc' },
    { key: 'dnd', icon: 'i-moon', cls: 'violet', titleKey: 'tDnd', descKey: 'tDndDesc' },
    { key: 'battery', icon: 'i-battery', cls: 'green', titleKey: 'tBattery', descKey: 'tBatteryDesc' },
    { key: 'fixedperf', icon: 'i-gauge', cls: 'cyan', titleKey: 'tPerf', descKey: 'tPerfDesc' },
    { key: 'lock60', icon: 'i-phone', cls: 'violet', titleKey: 'tLock', descKey: 'tLockDesc' }
  ];

  function renderStaticLists() {
    var list = $('#toggleList');
    if (list) {
      list.innerHTML = TOGGLE_DEFS.map(function (d) {
        return '<div class="toggle-row">' +
          '<span class="icon-wrap ' + d.cls + '"><svg class="ic"><use href="#' + d.icon + '"></use></svg></span>' +
          '<div class="toggle-text"><h3>' + esc(t(d.titleKey)) + '</h3><p>' + esc(t(d.descKey)) + '</p></div>' +
          '<button class="switch" role="switch" aria-checked="false" aria-label="' + esc(t(d.titleKey)) + '" data-toggle="' + d.key + '"><span class="knob"></span></button>' +
          '</div>';
      }).join('');
    }
    var grid = $('#dnsGrid');
    if (grid) {
      grid.innerHTML = DNS_ITEMS.map(function (d) {
        return '<button class="dns-item" data-dns="' + d.id + '">' +
          '<svg class="ic"><use href="#' + d.icon + '"></use></svg>' +
          '<span><span class="dns-name">' + esc(t(d.nameKey)) + '</span>' +
          '<span class="dns-sub">' + esc(t(d.subKey)) + '</span></span>' +
          '</button>';
      }).join('');
    }
  }

  function renderDns(s) {
    var mode = s.dnsMode || 'off';
    var host = s.dnsHost || '';
    if (mode === 'null' || host === 'null') { if (host === 'null') host = ''; if (mode === 'null') mode = 'off'; }
    var activeId = mode === 'hostname' ? (host === 'dns.adguard-dns.com' ? 'adguard' : host === 'one.one.one.one' ? 'cloudflare' : 'custom') : mode === 'opportunistic' ? 'auto' : 'off';
    $all('.dns-item').forEach(function (btn) {
      btn.classList.toggle('active', btn.getAttribute('data-dns') === activeId);
    });
    var customWrap = $('#customDnsWrap');
    if (activeId === 'custom') {
      customWrap.classList.remove('hidden');
      var input = $('#dnsHost');
      if (document.activeElement !== input && host) input.value = host;
    } else {
      customWrap.classList.add('hidden');
    }
    var label = '--';
    if (activeId === 'off') label = t('dnsOff');
    else if (activeId === 'auto') label = t('dnsAuto');
    else if (activeId === 'adguard') label = 'dns.adguard-dns.com';
    else if (activeId === 'cloudflare') label = 'one.one.one.one';
    else label = host || t('dnsCustom');
    $('#dnsCurrent').textContent = label;
  }

  // -------------------------------------------------------------------------
  // History chart
  // -------------------------------------------------------------------------
  function renderHistory(json) {
    var pts = (json && json.history) || [];
    var svg = $('#histChart'), empty = $('#histEmpty');
    if (!pts.length) {
      svg.classList.add('hidden');
      empty.classList.remove('hidden');
      $('#histTempNow').textContent = '--';
      $('#histLvlNow').textContent = '--';
      $('#histMeta').textContent = t('historyDesc');
      return;
    }
    svg.classList.remove('hidden');
    empty.classList.add('hidden');
    $('#histMeta').textContent = t('historyDesc') + ' (' + pts.length + ')';
    var temps = pts.map(function (p) { return Number(p[1]) || 0; });
    var lo = Math.min.apply(null, temps) - 2;
    var hi = Math.max.apply(null, temps) + 2;
    if (hi - lo < 4) hi = lo + 4;
    var n = pts.length;
    var tp = [], lp = [], xs = [];
    for (var i = 0; i < n; i++) {
      var x = n === 1 ? 160 : (i / (n - 1)) * 320;
      var yT = 90 - ((temps[i] - lo) / (hi - lo)) * 78;
      var yL = 90 - ((Number(pts[i][2]) || 0) / 100) * 78;
      xs.push(x);
      tp.push(x.toFixed(1) + ',' + Math.max(4, Math.min(92, yT)).toFixed(1));
      lp.push(x.toFixed(1) + ',' + Math.max(4, Math.min(92, yL)).toFixed(1));
    }
    var tLine = tp.join(' '), lLine = lp.join(' ');
    $('#lineTemp').setAttribute('points', tLine);
    $('#lineLvl').setAttribute('points', lLine);
    $('#areaTemp').setAttribute('points', tLine + ' ' + xs[n - 1].toFixed(1) + ',96 ' + xs[0].toFixed(1) + ',96');
    $('#areaLvl').setAttribute('points', lLine + ' ' + xs[n - 1].toFixed(1) + ',96 ' + xs[0].toFixed(1) + ',96');
    var last = pts[n - 1];
    $('#histTempNow').textContent = last[1] + '°C';
    $('#histLvlNow').textContent = last[2] + '%';
    if (last[3] === 1) $('#chargeChip').classList.remove('hidden');
  }

  // -------------------------------------------------------------------------
  // Gaming hub: app lists, library, freezer
  // -------------------------------------------------------------------------
  function rowFor(pkg, badgeHtml, actionAttr, actionIcon) {
    var label = LP.getAppLabel(pkg);
    return '<div class="app-row">' +
      LP.appIconHtml(pkg, label) +
      '<div class="app-meta"><strong>' + esc(label) + '</strong><small>' + esc(pkg) + '</small></div>' +
      (badgeHtml || '') +
      '<button class="icon-btn' + (actionIcon === 'i-x' ? ' danger' : '') + '" ' + actionAttr + ' aria-label="' + esc(actionIcon === 'i-x' ? t('remove') : t('editTitle')) + '">' +
      '<svg class="ic"><use href="#' + actionIcon + '"></use></svg></button></div>';
  }

  function renderAuto() {
    var el = $('#autoList');
    $('#autoCount').textContent = lists.auto.length;
    if (!lists.auto.length) { el.innerHTML = '<div class="empty-state">' + esc(t('noWatched')) + '</div>'; return; }
    el.innerHTML = lists.auto.map(function (pkg) {
      var badge = (status.autoActive === pkg) ? '<span class="badge ok">' + esc(t('activeBadge')) + '</span>' : '';
      return rowFor(pkg, badge, 'data-auto-del="' + esc(pkg) + '"', 'i-x');
    }).join('');
  }
  function renderFreeze() {
    var el = $('#freezeList');
    if (!lists.freeze.length) { el.innerHTML = '<div class="empty-state">' + esc(t('noFreezer')) + '</div>'; return; }
    el.innerHTML = lists.freeze.map(function (pkg) {
      return rowFor(pkg, '', 'data-freeze-del="' + esc(pkg) + '"', 'i-x');
    }).join('');
  }
  function renderLists() { renderAuto(); renderFreeze(); }

  function modeText(m) { return m === 'battery' ? t('modeBatt') : m === 'standard' ? t('modeStd') : t('modePerf'); }
  function scaleText(s) {
    var v = parseFloat(s);
    return (s === 'disable' || isNaN(v) || v >= 1) ? t('off') : v.toFixed(1) + 'x';
  }
  function findPreset(pkg) {
    for (var i = 0; i < presets.length; i++) if (presets[i].pkg === pkg) return presets[i];
    return null;
  }
  function renderLibrary() {
    var el = $('#libList');
    $('#libCount').textContent = presets.length;
    if (!presets.length) { el.innerHTML = '<div class="empty-state">' + esc(t('noGames')) + '</div>'; return; }
    el.innerHTML = presets.map(function (p) {
      var label = LP.getAppLabel(p.pkg);
      var badges = '<div class="app-badges">' +
        '<span class="badge ' + (p.mode === 'performance' ? 'ok' : p.mode === 'battery' ? 'warn' : '') + '">' + esc(modeText(p.mode)) + '</span>' +
        '<span class="badge">' + esc(scaleText(p.scale)) + '</span>' +
        (String(p.lock) === '1' ? '<span class="badge ok">60Hz</span>' : '') + '</div>';
      return '<div class="app-row">' +
        LP.appIconHtml(p.pkg, label) +
        '<div class="app-meta"><strong>' + esc(label) + '</strong><small>' + esc(p.pkg) + '</small></div>' +
        badges +
        '<button class="icon-btn" data-edit="' + esc(p.pkg) + '" aria-label="' + esc(t('editTitle')) + '"><svg class="ic"><use href="#i-edit"></use></svg></button>' +
        '</div>';
    }).join('');
  }

  function refreshGaming() {
    return Promise.all([engine('games'), engine('lists'), LP.fetchApps()]).then(function (res) {
      var g = parseJsonLine(res[0].stdout);
      var l = parseJsonLine(res[1].stdout);
      presets = (g && g.games) || [];
      lists = { auto: (l && l.auto) || [], freeze: (l && l.freeze) || [] };
      if (res[2]) { apps = res[2]; populateGameSelect(); }
      renderLibrary();
      renderLists();
      renderStatus(status);
    }).catch(function () {});
  }

  // -------------------------------------------------------------------------
  // Latency lab
  // -------------------------------------------------------------------------
  var PROVIDERS = [
    { host: '1.1.1.1', name: 'Cloudflare' },
    { host: '8.8.8.8', name: 'Google' },
    { host: '9.9.9.9', name: 'Quad9' },
    { host: '94.140.14.14', name: 'AdGuard' }
  ];
  function renderLatency(rows) {
    var latest = {};
    rows.forEach(function (x) { latest[x.host] = x; });
    var bestMs = null, bestHost = null;
    PROVIDERS.forEach(function (p) {
      var v = latest[p.host];
      if (v && typeof v.ms === 'number' && (bestMs === null || v.ms < bestMs)) { bestMs = v.ms; bestHost = p.host; }
    });
    var list = $('#netlabList');
    if (!rows.length) {
      list.innerHTML = '<div class="empty-state">' + esc(t('noLatency')) + '</div>';
    } else {
      list.innerHTML = PROVIDERS.map(function (p) {
        var v = latest[p.host];
        if (!v) {
          return '<div class="latency-row"><span class="l-name">' + esc(p.name) + '</span><span class="l-host">' + esc(p.host) + '</span><span class="l-bar"><i style="width:0%"></i></span><span class="l-ms">--</span></div>';
        }
        var width = Math.max(6, Math.min(100, (v.ms / 150) * 100));
        var cls = 'latency-row' + (v.ms > 80 ? ' slow' : '') + (p.host === bestHost ? ' best' : '');
        var badge = p.host === bestHost ? '<span class="badge ok">' + esc(t('bestHost')) + '</span>' : '';
        return '<div class="' + cls + '"><span class="l-name">' + esc(p.name) + '</span><span class="l-host">' + esc(p.host) + '</span>' +
          '<span class="l-bar"><i style="width:' + width.toFixed(0) + '%"></i></span>' +
          '<span class="l-ms">' + Number(v.ms).toFixed(1) + ' ms</span>' + badge + '</div>';
      }).join('');
    }
    var bars = $('#latencyBars');
    var recent = rows.slice(-30);
    if (!recent.length) {
      bars.innerHTML = '';
    } else {
      var max = Math.max.apply(null, recent.map(function (r) { return Number(r.ms) || 1; }));
      bars.innerHTML = recent.map(function (r) {
        var h = Math.max(8, Math.round((Number(r.ms) / max) * 100));
        return '<span class="bar" style="height:' + h + '%" title="' + esc(r.host + ' · ' + r.ms + ' ms') + '"></span>';
      }).join('');
    }
    $('#latencyMeta').textContent = t('latencyHistoryDesc') + (rows.length ? ' (' + rows.length + ')' : '');
  }
  function refreshLatency() {
    return engine('latency').then(function (r) {
      var j = parseJsonLine(r.stdout);
      renderLatency((j && j.latency) || []);
    }).catch(function () {});
  }

  // -------------------------------------------------------------------------
  // Live refresh
  // -------------------------------------------------------------------------
  function refreshLive() {
    if (refreshBusy) return Promise.resolve();
    refreshBusy = true;
    return Promise.all([
      engine('status').then(function (r) { renderStatus(parseJsonLine(r.stdout)); }),
      engine('toggles').then(function (r) { renderToggles(parseJsonLine(r.stdout)); })
    ]).catch(function () { /* keep last known state */ }).then(function () {
      refreshBusy = false;
    });
  }
  function refreshHistory() {
    return engine('history').then(function (r) {
      var j = parseJsonLine(r.stdout);
      renderHistory(j || { history: [] });
    }).catch(function () {});
  }
  function refreshLog() {
    return engine('log').then(function (r) {
      var out = norm(r.stdout).trim();
      $('#logBox').textContent = out || t('noActivity');
    }).catch(function () {});
  }
  function refreshEvents() {
    return engine('events').then(function (r) {
      var out = norm(r.stdout).trim();
      $('#eventsBox').textContent = out || t('noEvents');
    }).catch(function () {});
  }
  function refreshInfoLog() { return Promise.all([refreshLog(), refreshEvents()]); }

  function refreshAfter() {
    var tab = activeTab();
    var p = refreshLive();
    if (tab === 'gaming') return p.then(refreshGaming);
    if (tab === 'network') return p.then(refreshLatency);
    if (tab === 'info') return p.then(refreshInfoLog);
    if (tab === 'home') return p.then(refreshHistory);
    return p;
  }

  window.LPAPP = {
    get acting() { return acting; },
    get status() { return status; },
    get presets() { return presets; },
    get lists() { return lists; },
    get apps() { return apps; },
    get lastExport() { return lastExport; },
    set lastExport(v) { lastExport = v; },
    get ed() { return ed; },
    setApps: function (v) { apps = v; },
    activeTab: activeTab, isInfoTabActive: isInfoTabActive, setBusy: setBusy, toast: toast,
    openSheet: openSheet, closeSheet: closeSheet, setSwitch: setSwitch, getSwitch: getSwitch,
    runAction: runAction, runSilent: runSilent, resultKind: resultKind, finishExec: finishExec,
    renderStatus: renderStatus, populateGameSelect: populateGameSelect, renderToggles: renderToggles,
    renderDns: renderDns, renderStaticLists: renderStaticLists, renderHistory: renderHistory,
    renderLists: renderLists, renderAuto: renderAuto, renderFreeze: renderFreeze, renderLibrary: renderLibrary,
    refreshGaming: refreshGaming, renderLatency: renderLatency, refreshLatency: refreshLatency,
    refreshLive: refreshLive, refreshHistory: refreshHistory, refreshLog: refreshLog, refreshEvents: refreshEvents,
    refreshInfoLog: refreshInfoLog, refreshAfter: refreshAfter, findPreset: findPreset,
    modeText: modeText, scaleText: scaleText, DNS_ITEMS: DNS_ITEMS, PROVIDERS: PROVIDERS
  };
})();
