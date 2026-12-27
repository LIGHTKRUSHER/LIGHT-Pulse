/* LIGHT Pulse WebUI - vanilla JS, no external dependencies, no emoji icons */
(function () {
  'use strict';

  // -------------------------------------------------------------------------
  // Localization (English default, Indonesian follows system language)
  // -------------------------------------------------------------------------
  var I18N = {
    en: {
      tagline: 'Hybrid Gaming & Daily',
      temp: 'Battery temp', level: 'Battery level', ram: 'Free RAM', active: 'Active profile',
      profiles: 'Profiles', activeBadge: 'ACTIVE',
      gaming: 'Gaming',
      gamingDesc: 'Snappy animations, DND, fixed performance mode, game downscale and root-only kernel tuning.',
      daily: 'Daily',
      dailyDesc: 'Battery saver, calm notifications, snappy UI and cache cleanup for everyday use.',
      targetGame: 'Target game (optional)', noGame: 'None selected',
      applyGaming: 'Apply Gaming', applyDaily: 'Apply Daily',
      thermalGuard: 'Thermal Guard',
      thermalDesc: 'Warns at 42°C and auto-restores every tweak when the battery reaches 44°C.',
      restore: 'Restore Defaults',
      quickTweaks: 'Quick Tweaks',
      quickDesc: 'Independent switches. Every change is recorded so Restore Defaults can undo it.',
      tAnim: 'Animations 0.5x', tAnimDesc: 'Faster window, transition and animator scales.',
      tHeads: 'Heads-up notifications', tHeadsDesc: 'Pop-up notification banners on the status bar.',
      tDnd: 'Do Not Disturb', tDndDesc: 'Silence calls and notifications while gaming or resting.',
      tBattery: 'Battery Saver', tBatteryDesc: 'Reduce background activity to save battery.',
      tPerf: 'Fixed Performance Mode', tPerfDesc: 'Ask the platform for sustained peak performance (Android 11+).',
      tLock: 'Lock 60Hz', tLockDesc: 'Pin minimum and peak refresh rate to 60Hz for stable pacing.',
      smartDns: 'Smart DNS',
      dnsDesc: 'Private DNS over TLS. Works without root through Android global settings.',
      dnsOff: 'Off', dnsOffDesc: 'System default',
      dnsAuto: 'Automatic', dnsAutoDesc: 'Opportunistic DoT',
      dnsAdguard: 'AdGuard DNS', dnsAdguardDesc: 'dns.adguard-dns.com',
      dnsCloudflare: 'Cloudflare', dnsCloudflareDesc: 'one.one.one.one',
      dnsCustom: 'Custom', dnsCustomDesc: 'Your own hostname',
      customHost: 'Custom DNS hostname', save: 'Save',
      testConn: 'Test connection', saveBtn: 'Save',
      info: 'Info', version: 'Version', author: 'Author', mode: 'Privilege mode', androidApi: 'Android API',
      limitations: 'Limitations',
      lim1: 'Non-root mode (AxManager shell / Shizuku) cannot write kernel parameters such as TCP BBR, swappiness or vfs_cache_pressure. Those run only in root mode.',
      lim2: 'Some OEM ROMs ignore or block specific settings, DND, fixed performance mode or cmd game commands. Skipped lines are reported honestly.',
      lim3: 'AxManager service must be running for WebUI actions, boot scripts and Thermal Guard notifications. Battery optimisation may delay background checks.',
      lim4: 'This plugin tunes system settings only. It cannot raise FPS above what the game and GPU allow, and it does not modify game files.',
      activityLog: 'Activity log', events: 'Thermal Guard events',
      navHome: 'Home', navTweaks: 'Tweaks', navNetwork: 'Network', navInfo: 'Info',
      rootMode: 'ROOT', shellMode: 'SHELL',
      rootHint: 'Running as root: all tweaks including kernel parameters are available.',
      shellHint: 'Running as shell (AxManager / Shizuku): settings tweaks work, kernel parameters are skipped.',
      working: 'Working...',
      done: 'Done', partial: 'Partially applied - check output', failed: 'Failed - check output',
      noBridge: 'WebUI bridge not available. Open this page inside AxManager.',
      unknown: 'Unknown', activeGaming: 'Gaming', activeDaily: 'Daily', activeNone: 'None',
      logRefresh: 'Log refreshed', noActivity: 'No activity yet.', noEvents: 'No Thermal Guard events yet.',
      outputTitle: 'Output', saved: 'Saved', targetSaved: 'Target game saved'
    },
    id: {
      tagline: 'Hybrid Gaming & Harian',
      temp: 'Suhu baterai', level: 'Level baterai', ram: 'RAM bebas', active: 'Profil aktif',
      profiles: 'Profil', activeBadge: 'AKTIF',
      gaming: 'Gaming',
      gamingDesc: 'Animasi cepat, DND, fixed performance mode, game downscale, dan tuning kernel (khusus root).',
      daily: 'Harian',
      dailyDesc: 'Battery saver, notifikasi tenang, UI responsif, dan bersih-bersih cache untuk pemakaian harian.',
      targetGame: 'Game target (opsional)', noGame: 'Tidak ada',
      applyGaming: 'Terapkan Gaming', applyDaily: 'Terapkan Harian',
      thermalGuard: 'Thermal Guard',
      thermalDesc: 'Beri peringatan di 42°C dan otomatis mengembalikan semua tweak saat baterai mencapai 44°C.',
      restore: 'Kembalikan Default',
      quickTweaks: 'Tweak Cepat',
      quickDesc: 'Saklar mandiri. Semua perubahan dicatat supaya bisa dibatalkan lewat Kembalikan Default.',
      tAnim: 'Animasi 0.5x', tAnimDesc: 'Skala animasi jendela, transisi, dan animator lebih cepat.',
      tHeads: 'Notifikasi heads-up', tHeadsDesc: 'Banner notifikasi pop-up di status bar.',
      tDnd: 'Jangan Ganggu', tDndDesc: 'Senyapkan panggilan dan notifikasi saat gaming atau istirahat.',
      tBattery: 'Hemat Baterai', tBatteryDesc: 'Kurangi aktivitas latar belakang untuk menghemat baterai.',
      tPerf: 'Fixed Performance Mode', tPerfDesc: 'Minta performa puncak berkelanjutan ke platform (Android 11+).',
      tLock: 'Kunci 60Hz', tLockDesc: 'Kunci refresh rate minimum dan puncak ke 60Hz agar pacing stabil.',
      smartDns: 'Smart DNS',
      dnsDesc: 'Private DNS over TLS. Jalan tanpa root lewat pengaturan global Android.',
      dnsOff: 'Mati', dnsOffDesc: 'Default sistem',
      dnsAuto: 'Otomatis', dnsAutoDesc: 'DoT oportunistik',
      dnsAdguard: 'AdGuard DNS', dnsAdguardDesc: 'dns.adguard-dns.com',
      dnsCloudflare: 'Cloudflare', dnsCloudflareDesc: 'one.one.one.one',
      dnsCustom: 'Custom', dnsCustomDesc: 'Hostname pilihanmu',
      customHost: 'Hostname DNS custom', save: 'Simpan',
      testConn: 'Tes koneksi', saveBtn: 'Simpan',
      info: 'Info', version: 'Versi', author: 'Author', mode: 'Mode akses', androidApi: 'Android API',
      limitations: 'Keterbatasan',
      lim1: 'Mode non-root (shell AxManager / Shizuku) tidak bisa menulis parameter kernel seperti TCP BBR, swappiness, atau vfs_cache_pressure. Itu hanya jalan di mode root.',
      lim2: 'Sebagian ROM OEM mengabaikan atau memblokir setting tertentu, DND, fixed performance mode, atau perintah cmd game. Baris yang dilewati dilaporkan apa adanya.',
      lim3: 'Layanan AxManager harus aktif untuk aksi WebUI, skrip boot, dan notifikasi Thermal Guard. Optimasi baterai bisa menunda pengecekan latar belakang.',
      lim4: 'Plugin ini hanya menyetel pengaturan sistem. Tidak bisa menaikkan FPS melebihi kemampuan game dan GPU, dan tidak mengubah file game.',
      activityLog: 'Log aktivitas', events: 'Event Thermal Guard',
      navHome: 'Beranda', navTweaks: 'Tweak', navNetwork: 'Jaringan', navInfo: 'Info',
      rootMode: 'ROOT', shellMode: 'SHELL',
      rootHint: 'Berjalan sebagai root: semua tweak termasuk parameter kernel tersedia.',
      shellHint: 'Berjalan sebagai shell (AxManager / Shizuku): tweak settings jalan, parameter kernel dilewati.',
      working: 'Memproses...',
      done: 'Selesai', partial: 'Sebagian berhasil - cek output', failed: 'Gagal - cek output',
      noBridge: 'Bridge WebUI tidak tersedia. Buka halaman ini di dalam AxManager.',
      unknown: 'Tidak diketahui', activeGaming: 'Gaming', activeDaily: 'Harian', activeNone: 'Tidak ada',
      logRefresh: 'Log diperbarui', noActivity: 'Belum ada aktivitas.', noEvents: 'Belum ada event Thermal Guard.',
      outputTitle: 'Output', saved: 'Tersimpan', targetSaved: 'Game target tersimpan'
    }
  };

  var LANG = (navigator.language || 'en').toLowerCase().indexOf('id') === 0 ? 'id' : 'en';
  var T = I18N[LANG];

  function t(key) { return Object.prototype.hasOwnProperty.call(T, key) ? T[key] : key; }
  function $(sel) { return document.querySelector(sel); }
  function $all(sel) { return Array.prototype.slice.call(document.querySelectorAll(sel)); }

  // -------------------------------------------------------------------------
  // Bridge (ksu / Axeron) with async-first callback and sync fallback
  // -------------------------------------------------------------------------
  var bridge = window.ksu || window.Axeron || null;
  var asyncMode = null;
  var seq = 0;
  var modDir = '';

  function syncExec(cmd) {
    try {
      var r = bridge.exec(cmd);
      if (typeof r === 'string' && r.trim().charAt(0) === '{') {
        try {
          var j = JSON.parse(r);
          if (j && typeof j.stdout === 'string') {
            return { errno: Number(j.errno) || 0, stdout: j.stdout, stderr: j.stderr || '' };
          }
        } catch (e) { /* plain stdout that looks like JSON */ }
      }
      return { errno: 0, stdout: String(r == null ? '' : r), stderr: '' };
    } catch (e) {
      return { errno: 1, stdout: '', stderr: String(e) };
    }
  }

  function probeAsync() {
    return new Promise(function (resolve) {
      if (asyncMode !== null) return resolve(asyncMode);
      if (!bridge || typeof bridge.exec !== 'function') {
        asyncMode = false;
        return resolve(false);
      }
      var name = '__lp_probe_' + (++seq);
      var settled = false;
      var timer = setTimeout(function () {
        if (settled) return;
        settled = true;
        cleanup();
        asyncMode = false;
        resolve(false);
      }, 700);
      function cleanup() {
        clearTimeout(timer);
        try { delete window[name]; } catch (e) { window[name] = undefined; }
      }
      window[name] = function () {
        if (settled) return;
        settled = true;
        cleanup();
        asyncMode = true;
        resolve(true);
      };
      try {
        bridge.exec(':', '{}', name);
      } catch (e) {
        if (settled) return;
        settled = true;
        cleanup();
        asyncMode = false;
        resolve(false);
      }
    });
  }

  function run(cmd) {
    if (!bridge) {
      return Promise.resolve({ errno: 127, stdout: '', stderr: t('noBridge') });
    }
    if (!modDir) {
      try {
        if (window.ksu && typeof window.ksu.moduleInfo === 'function') {
          var info = JSON.parse(window.ksu.moduleInfo() || '{}');
          if (info && info.moduleDir) modDir = info.moduleDir;
        }
      } catch (e) { modDir = ''; }
    }
    return probeAsync().then(function (isAsync) {
      if (!isAsync) return syncExec(cmd);
      return new Promise(function (resolve) {
        var name = '__lp_cb_' + (++seq);
        var done = false;
        function finish(r) { if (done) return; done = true; resolve(r); }
        window[name] = function (errno, stdout, stderr) {
          try { delete window[name]; } catch (e) { window[name] = undefined; }
          finish({ errno: Number(errno) || 0, stdout: String(stdout == null ? '' : stdout), stderr: String(stderr == null ? '' : stderr) });
        };
        try {
          bridge.exec(cmd, JSON.stringify(modDir ? { cwd: modDir } : {}), name);
        } catch (e) {
          try { delete window[name]; } catch (e2) { window[name] = undefined; }
          finish(syncExec(cmd));
        }
      });
    });
  }

  function norm(s) {
    s = String(s == null ? '' : s);
    if (s.indexOf('\n') === -1 && s.indexOf('\\n') !== -1) s = s.replace(/\\n/g, '\n');
    return s;
  }

  function engine(args) {
    return run('sh scripts/engine.sh ' + args);
  }

  function parseJsonLine(text) {
    var lines = norm(text).trim().split('\n');
    for (var i = lines.length - 1; i >= 0; i--) {
      var line = lines[i].trim();
      if (line.charAt(0) === '{') {
        try { return JSON.parse(line); } catch (e) { /* try earlier line */ }
      }
    }
    return null;
  }

  // -------------------------------------------------------------------------
  // UI helpers
  // -------------------------------------------------------------------------
  var acting = false;
  var refreshBusy = false;
  var toastTimer = null;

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

  function openSheet(title, out, result) {
    var sheet = $('#sheet');
    var backdrop = $('#sheetBackdrop');
    $('#sheetTitle').textContent = title || t('outputTitle');
    $('#sheetOut').textContent = out && out.trim() ? out.trim() : '(no output)';
    var badge = $('#sheetBadge');
    badge.className = 'sheet-badge ' + (result || '');
    badge.textContent = result === 'ok' ? 'OK' : result === 'partial' ? 'PARTIAL' : result === 'fail' ? 'FAILED' : '';
    sheet.classList.remove('hidden');
    backdrop.classList.remove('hidden');
  }

  function closeSheet() {
    $('#sheet').classList.add('hidden');
    $('#sheetBackdrop').classList.add('hidden');
  }

  function resultKind(res) {
    return res === 'ok' ? 'ok' : res === 'partial' ? 'warn' : 'err';
  }

  function runAction(args, title) {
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
      var clean = out.replace(/^::result:.*$/gm, '').trim();
      openSheet(title, clean, result);
      toast(result === 'ok' ? t('done') : result === 'partial' ? t('partial') : t('failed'), resultKind(result));
      acting = false;
      setBusy(false);
      return refreshLive().then(function () {
        if (isInfoTabActive()) refreshLog();
        return result;
      });
    }).catch(function (e) {
      acting = false;
      setBusy(false);
      openSheet(title, String(e), 'fail');
      toast(t('failed'), 'err');
      return 'fail';
    });
  }

  function isInfoTabActive() {
    var sec = $('#tab-info');
    return sec && sec.classList.contains('active');
  }

  // -------------------------------------------------------------------------
  // Live status refresh
  // -------------------------------------------------------------------------
  function renderStatus(s) {
    if (!s) return;
    var modePill = $('#modePill');
    var isRoot = s.mode === 'root';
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
    $('#infoMode').textContent = isRoot ? 'Root' : 'Shell (AxManager / Shizuku)';
    $('#infoApi').textContent = s.api ? String(s.api) : '--';

    var sel = $('#gameSelect');
    if (sel && !sel.disabled) {
      var want = s.game || 'none';
      var found = false;
      for (var i = 0; i < sel.options.length; i++) {
        if (sel.options[i].value === want) { found = true; break; }
      }
      if (!found && want !== 'none') {
        var o = document.createElement('option');
        o.value = want;
        o.textContent = want;
        sel.appendChild(o);
      }
      sel.value = want;
    }
  }

  function setSwitch(el, on) {
    if (!el) return;
    el.setAttribute('aria-checked', on ? 'true' : 'false');
  }

  function renderToggles(s) {
    if (!s) return;
    for (var key in s) {
      if (!Object.prototype.hasOwnProperty.call(s, key)) continue;
      var sw = document.querySelector('.switch[data-toggle="' + key + '"]');
      if (sw) setSwitch(sw, !!s[key]);
    }
    renderDns(s);
  }

  var DNS_ITEMS = [
    { id: 'off', icon: 'i-x', nameKey: 'dnsOff', subKey: 'dnsOffDesc' },
    { id: 'auto', icon: 'i-refresh', nameKey: 'dnsAuto', subKey: 'dnsAutoDesc' },
    { id: 'adguard', icon: 'i-shield', nameKey: 'dnsAdguard', subKey: 'dnsAdguardDesc' },
    { id: 'cloudflare', icon: 'i-globe', nameKey: 'dnsCloudflare', subKey: 'dnsCloudflareDesc' },
    { id: 'custom', icon: 'i-sliders', nameKey: 'dnsCustom', subKey: 'dnsCustomDesc' }
  ];

  function renderDns(s) {
    var mode = s.dnsMode || 'off';
    var host = s.dnsHost || '';
    if (mode === 'null') mode = 'off';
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
    list.innerHTML = TOGGLE_DEFS.map(function (d) {
      return '<div class="toggle-row">' +
        '<span class="icon-wrap ' + d.cls + '"><svg class="ic"><use href="#' + d.icon + '"></use></svg></span>' +
        '<div class="toggle-text"><h3>' + escapeHtml(t(d.titleKey)) + '</h3><p>' + escapeHtml(t(d.descKey)) + '</p></div>' +
        '<button class="switch" role="switch" aria-checked="false" aria-label="' + escapeHtml(t(d.titleKey)) + '" data-toggle="' + d.key + '"><span class="knob"></span></button>' +
        '</div>';
    }).join('');

    var grid = $('#dnsGrid');
    grid.innerHTML = DNS_ITEMS.map(function (d) {
      return '<button class="dns-item" data-dns="' + d.id + '">' +
        '<svg class="ic"><use href="#' + d.icon + '"></use></svg>' +
        '<span><span class="dns-name">' + escapeHtml(t(d.nameKey)) + '</span>' +
        '<span class="dns-sub">' + escapeHtml(t(d.subKey)) + '</span></span>' +
        '</button>';
    }).join('');
    $('#dnsHost').placeholder = 'dns.example.com';
  }

  function escapeHtml(s) {
    return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }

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

  function refreshInfoLog() {
    Promise.all([refreshLog(), refreshEvents()]);
  }

  // -------------------------------------------------------------------------
  // Game picker (uses KSU WebUI API when available)
  // -------------------------------------------------------------------------
  function loadGames() {
    var sel = $('#gameSelect');
    if (!window.ksu || typeof window.ksu.listPackages !== 'function' || typeof window.ksu.getPackagesInfo !== 'function') {
      sel.disabled = true;
      return;
    }
    setTimeout(function () {
      try {
        var pkgs = JSON.parse(window.ksu.listPackages('user') || '[]');
        if (!Array.isArray(pkgs) || !pkgs.length) { sel.disabled = true; return; }
        if (pkgs.length > 160) pkgs = pkgs.slice(0, 160);
        var infos = JSON.parse(window.ksu.getPackagesInfo(JSON.stringify(pkgs)) || '[]');
        var items = [];
        for (var i = 0; i < infos.length; i++) {
          var it = infos[i];
          if (!it || !it.packageName || it.error) continue;
          items.push({ pkg: it.packageName, label: it.appLabel || it.packageName });
        }
        items.sort(function (a, b) { return a.label.localeCompare(b.label); });
        sel.innerHTML = '';
        var none = document.createElement('option');
        none.value = 'none';
        none.textContent = t('noGame');
        sel.appendChild(none);
        for (var j = 0; j < items.length; j++) {
          var o = document.createElement('option');
          o.value = items[j].pkg;
          o.textContent = items[j].label + '  ·  ' + items[j].pkg;
          sel.appendChild(o);
        }
        sel.disabled = false;
        engine('status').then(function (r) {
          var s = parseJsonLine(r.stdout);
          if (s && s.game) sel.value = s.game;
        });
      } catch (e) {
        sel.disabled = true;
      }
    }, 50);
  }

  // -------------------------------------------------------------------------
  // Event wiring
  // -------------------------------------------------------------------------
  function switchTab(name) {
    $all('.tab').forEach(function (sec) { sec.classList.toggle('active', sec.id === 'tab-' + name); });
    $all('.nav-btn').forEach(function (btn) { btn.classList.toggle('active', btn.getAttribute('data-tab') === name); });
    if (name === 'info') refreshInfoLog();
    window.scrollTo(0, 0);
  }

  function bindEvents() {
    $all('.nav-btn').forEach(function (btn) {
      btn.addEventListener('click', function () { switchTab(btn.getAttribute('data-tab')); });
    });

    $('#sheetClose').addEventListener('click', closeSheet);
    $('#sheetBackdrop').addEventListener('click', closeSheet);

    $('#btnGaming').addEventListener('click', function () {
      runAction('apply gaming', t('gaming'));
    });
    $('#btnDaily').addEventListener('click', function () {
      runAction('apply daily', t('daily'));
    });
    $('#btnRestore').addEventListener('click', function () {
      runAction('restore', t('restore'));
    });

    $('#gameSelect').addEventListener('change', function (e) {
      var val = e.target.value || 'none';
      var prev = (window.__lpStatus && window.__lpStatus.game) || 'none';
      runAction('set-game ' + (val === 'none' ? 'none' : val), t('targetGame')).then(function (res) {
        if (res === 'ok') toast(t('targetSaved'), 'ok');
        if (res !== 'ok') e.target.value = prev || 'none';
      });
    });

    $('#swGuard').addEventListener('click', function () {
      var btn = $('#swGuard');
      var next = btn.getAttribute('aria-checked') !== 'true';
      btn.disabled = true;
      runAction('guard ' + (next ? 'on' : 'off'), t('thermalGuard')).then(function () { btn.disabled = false; });
    });

    $('#toggleList').addEventListener('click', function (e) {
      var sw = e.target.closest ? e.target.closest('.switch') : null;
      if (!sw) return;
      var key = sw.getAttribute('data-toggle');
      var next = sw.getAttribute('aria-checked') !== 'true';
      sw.disabled = true;
      runAction('toggle ' + key + ' ' + (next ? 'on' : 'off'), sw.getAttribute('aria-label') || key).then(function () { sw.disabled = false; });
    });

    $('#dnsGrid').addEventListener('click', function (e) {
      var btn = e.target.closest ? e.target.closest('.dns-item') : null;
      if (!btn) return;
      var id = btn.getAttribute('data-dns');
      if (id === 'custom') {
        var wrap = $('#customDnsWrap');
        wrap.classList.toggle('hidden');
        if (!wrap.classList.contains('hidden')) $('#dnsHost').focus();
        return;
      }
      runAction('dns ' + id, t('smartDns'));
    });

    $('#btnDnsSave').addEventListener('click', function () {
      var host = ($('#dnsHost').value || '').trim();
      if (!/^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$/.test(host) || host.indexOf('..') !== -1) {
        toast('Invalid hostname', 'err');
        return;
      }
      runAction('dns custom ' + host, t('smartDns'));
    });

    $('#btnPing').addEventListener('click', function () {
      var cur = ($('#dnsCurrent').textContent || '').trim();
      var host = cur === 'dns.adguard-dns.com' || cur === 'one.one.one.one' ? cur : '1.1.1.1';
      runAction('ping ' + host, t('testConn'));
    });

    $('#btnLogRefresh').addEventListener('click', function () {
      refreshInfoLog();
      toast(t('logRefresh'), 'ok');
    });
  }

  // -------------------------------------------------------------------------
  // Boot
  // -------------------------------------------------------------------------
  function applyStaticText() {
    $all('[data-i18n]').forEach(function (el) {
      var key = el.getAttribute('data-i18n');
      if (Object.prototype.hasOwnProperty.call(T, key)) el.textContent = T[key];
    });
    document.documentElement.lang = LANG === 'id' ? 'id' : 'en';
  }

  function boot() {
    applyStaticText();
    renderStaticLists();
    bindEvents();
    loadGames();
    refreshLive();
    refreshInfoLog();

    setInterval(function () {
      if (document.visibilityState === 'visible' && !acting) refreshLive();
    }, 5000);

    setInterval(function () {
      if (document.visibilityState === 'visible' && !acting && isInfoTabActive()) refreshInfoLog();
    }, 12000);
  }

  // Keep last status for change handlers
  var _origRenderStatus = renderStatus;
  renderStatus = function (s) {
    if (s) window.__lpStatus = s;
    _origRenderStatus(s);
  };

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();
