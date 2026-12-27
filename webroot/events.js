/* LIGHT Pulse WebUI - events, pickers, editor, export/import, boot */
(function () {
  'use strict';
  var LP = window.LP, A = window.LPAPP;
  var t = LP.t, $ = LP.$, $all = LP.$all, esc = LP.escapeHtml, engine = LP.engine;

  // -------------------------------------------------------------------------
  // App picker
  // -------------------------------------------------------------------------
  var pickerMode = null;

  function renderPickerList(q) {
    var el = $('#pickerList');
    if (!A.apps) {
      el.innerHTML = '<div class="empty-state">' + esc(t('noAutoBridge')) + '</div>';
      return;
    }
    q = String(q || '').toLowerCase();
    var items = A.apps.filter(function (it) {
      if (!q) return true;
      return it.label.toLowerCase().indexOf(q) !== -1 || it.pkg.toLowerCase().indexOf(q) !== -1;
    });
    if (!items.length) {
      el.innerHTML = '<div class="empty-state">' + esc(t('noApps')) + '</div>';
      return;
    }
    el.innerHTML = items.slice(0, 160).map(function (it) {
      var on = false;
      if (pickerMode === 'auto') on = A.lists.auto.indexOf(it.pkg) !== -1;
      else if (pickerMode === 'freeze') on = A.lists.freeze.indexOf(it.pkg) !== -1;
      else on = !!A.findPreset(it.pkg);
      return '<button type="button" class="picker-row' + (on ? ' on' : '') + '" data-pkg="' + esc(it.pkg) + '">' +
        LP.appIconHtml(it.pkg, it.label) +
        '<div class="app-meta"><strong>' + esc(it.label) + '</strong><small>' + esc(it.pkg) + '</small></div>' +
        (on ? '<svg class="ic pick-mark"><use href="#i-check"></use></svg>' : '') +
        '</button>';
    }).join('');
  }

  function openPicker(mode) {
    pickerMode = mode;
    $('#pickerTitle').textContent = t(mode === 'auto' ? 'pickTitleAuto' : mode === 'freeze' ? 'pickTitleFreeze' : 'pickTitleGame');
    $('#pickerSearch').value = '';
    $('#pickerList').innerHTML = '<div class="empty-state">' + esc(t('working')) + '</div>';
    $('#pickerBackdrop').classList.remove('hidden');
    $('#picker').classList.remove('hidden');
    LP.fetchApps().then(function (items) {
      if (items && !A.apps) {
        A.setApps(items);
        A.populateGameSelect();
        A.renderLibrary();
        A.renderLists();
      }
      renderPickerList('');
    });
  }
  function closePicker() {
    $('#picker').classList.add('hidden');
    $('#pickerBackdrop').classList.add('hidden');
    pickerMode = null;
  }

  // -------------------------------------------------------------------------
  // Game preset editor
  // -------------------------------------------------------------------------
  function copyIcon(el, pkg, label) {
    var temp = document.createElement('div');
    temp.innerHTML = LP.appIconHtml(pkg, label);
    var n = temp.firstChild;
    el.className = n.className;
    el.removeAttribute('style');
    var st = n.getAttribute('style');
    if (st) el.setAttribute('style', st);
    el.innerHTML = n.innerHTML;
  }
  function setEdScaleLabel() {
    var v = parseFloat($('#edScale').value) || 0.8;
    $('#edScaleVal').textContent = v >= 0.999 ? t('off') : v.toFixed(1) + 'x';
  }
  function openEditor(pkg, preset) {
    A.ed.pkg = pkg;
    var label = LP.getAppLabel(pkg);
    $('#editorTitle').textContent = label;
    $('#editorSub').textContent = pkg;
    copyIcon($('#editorIcon'), pkg, label);
    A.ed.mode = preset ? preset.mode : 'performance';
    $all('#modeSeg button').forEach(function (b) {
      b.classList.toggle('active', b.getAttribute('data-mode') === A.ed.mode);
    });
    var scaleVal = 0.8;
    if (preset) scaleVal = preset.scale === 'disable' ? 1 : (parseFloat(preset.scale) || 0.8);
    $('#edScale').value = scaleVal;
    setEdScaleLabel();
    A.setSwitch($('#edLock'), !!(preset && String(preset.lock) === '1'));
    $('#editorBackdrop').classList.remove('hidden');
    $('#editor').classList.remove('hidden');
  }
  function closeEditor() {
    $('#editor').classList.add('hidden');
    $('#editorBackdrop').classList.add('hidden');
    A.ed.pkg = null;
  }

  // -------------------------------------------------------------------------
  // Export / import helpers
  // -------------------------------------------------------------------------
  function copyText(text) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      return navigator.clipboard.writeText(text);
    }
    return new Promise(function (resolve, reject) {
      try {
        var ta = document.createElement('textarea');
        ta.value = text;
        ta.style.position = 'fixed';
        ta.style.opacity = '0';
        document.body.appendChild(ta);
        ta.select();
        var ok = document.execCommand('copy');
        document.body.removeChild(ta);
        if (ok) resolve(); else reject(new Error('copy failed'));
      } catch (e) { reject(e); }
    });
  }

  function importFromText(text) {
    var obj;
    try { obj = JSON.parse(String(text)); } catch (e) { A.toast(t('importBadFile'), 'err'); return; }
    if (!obj || obj.type !== 'light-pulse-preset' || !obj.config || typeof obj.config !== 'object') {
      A.toast(t('importBadFile'), 'err');
      return;
    }
    var pkgRe = /^[A-Za-z0-9._]+$/;
    var lines = ['LPX1'];
    var cfg = obj.config;
    ['thermal_guard', 'guard_warn', 'guard_restore', 'charging_guard', 'charging_warn', 'auto_profile', 'auto_poll'].forEach(function (k) {
      if (cfg[k] != null && /^[0-9]+$/.test(String(cfg[k]))) lines.push('cfg|' + k + '|' + String(cfg[k]));
    });
    if (typeof cfg.game_package === 'string' && pkgRe.test(cfg.game_package)) lines.push('cfg|game_package|' + cfg.game_package);
    (Array.isArray(obj.games) ? obj.games : []).forEach(function (g) {
      if (!Array.isArray(g) || !pkgRe.test(String(g[0]))) return;
      var m = ['standard', 'performance', 'battery'].indexOf(g[1]) !== -1 ? g[1] : 'performance';
      var sc = String(g[2] == null ? '0.8' : g[2]);
      if (sc === '1' || sc === '1.0') sc = 'disable';
      if (!/^(disable|0\.[5-9])$/.test(sc)) sc = '0.8';
      lines.push('game|' + g[0] + '|' + m + '|' + sc + '|' + (g[3] ? 1 : 0));
    });
    (Array.isArray(obj.auto) ? obj.auto : []).forEach(function (p) {
      if (pkgRe.test(String(p))) lines.push('auto|' + p);
    });
    (Array.isArray(obj.freeze) ? obj.freeze : []).forEach(function (p) {
      if (pkgRe.test(String(p))) lines.push('freeze|' + p);
    });
    var b64;
    try { b64 = btoa(lines.join('\n') + '\n'); } catch (e) { A.toast(t('importBadFile'), 'err'); return; }
    A.runAction('import-preset ' + b64, t('importPreset')).then(function (r) {
      if (r === 'ok') A.toast(t('importedToast'), 'ok');
    });
  }

  // -------------------------------------------------------------------------
  // Tab switching + shortcut
  // -------------------------------------------------------------------------
  function switchTab(name) {
    $all('.tab').forEach(function (sec) { sec.classList.toggle('active', sec.id === 'tab-' + name); });
    $all('.nav-btn').forEach(function (btn) { btn.classList.toggle('active', btn.getAttribute('data-tab') === name); });
    if (name === 'info') A.refreshInfoLog();
    else if (name === 'network') A.refreshLatency();
    else if (name === 'home') A.refreshHistory();
    else if (name === 'gaming') A.refreshGaming();
    window.scrollTo(0, 0);
  }

  function initShortcut() {
    var fn = LP.findShortcutApi();
    var btn = $('#btnShortcut'), hint = $('#shortcutHint');
    if (!btn || !hint) return;
    if (fn) {
      btn.classList.remove('hidden');
      hint.classList.add('hidden');
      btn.addEventListener('click', function () {
        try { fn(); A.toast(t('done'), 'ok'); }
        catch (e) { A.toast(String(e), 'err'); }
      });
    } else {
      hint.classList.remove('hidden');
    }
  }

  // -------------------------------------------------------------------------
  // Bind all events
  // -------------------------------------------------------------------------
  function bindEvents() {
    $all('.nav-btn').forEach(function (btn) {
      btn.addEventListener('click', function () { switchTab(btn.getAttribute('data-tab')); });
    });

    $('#sheetClose').addEventListener('click', A.closeSheet);
    $('#sheetBackdrop').addEventListener('click', A.closeSheet);

    $('#btnGaming').addEventListener('click', function () { A.runAction('apply gaming', t('gaming')); });
    $('#btnDaily').addEventListener('click', function () { A.runAction('apply daily', t('daily')); });
    $('#btnRestore').addEventListener('click', function () { A.runAction('restore', t('restore')); });

    $('#gameSelect').addEventListener('change', function (e) {
      var val = e.target.value || 'none';
      var prev = A.status.game || 'none';
      A.runAction('set-game ' + val, t('targetGame')).then(function (res) {
        if (res === 'ok') A.toast(t('targetSaved'), 'ok');
        if (res && res !== 'ok') e.target.value = prev;
      });
    });

    $('#swGuard').addEventListener('click', function () {
      var btn = $('#swGuard');
      var next = !A.getSwitch(btn);
      btn.disabled = true;
      A.runAction('guard ' + (next ? 'on' : 'off'), t('thermalGuard')).then(function () { btn.disabled = false; });
    });

    $('#swAuto').addEventListener('click', function () {
      var btn = $('#swAuto');
      var next = !A.getSwitch(btn);
      btn.disabled = true;
      A.runAction('autocfg ' + (next ? 'on' : 'off'), t('autoProfile')).then(function () { btn.disabled = false; });
    });

    $('#swCharge').addEventListener('click', function () {
      var btn = $('#swCharge');
      var next = !A.getSwitch(btn);
      btn.disabled = true;
      var temp = $('#rngChargeTemp').value || '40';
      A.runSilent('chargecfg ' + (next ? 'on' : 'off') + ' ' + temp, t('chargingGuard')).then(function () { btn.disabled = false; });
    });

    $('#toggleList').addEventListener('click', function (e) {
      var sw = e.target.closest ? e.target.closest('.switch') : null;
      if (!sw) return;
      var key = sw.getAttribute('data-toggle');
      var next = !A.getSwitch(sw);
      sw.disabled = true;
      A.runAction('toggle ' + key + ' ' + (next ? 'on' : 'off'), sw.getAttribute('aria-label') || key).then(function () { sw.disabled = false; });
    });

    // --- Sliders -----------------------------------------------------------
    var rngAnim = $('#rngAnim'), rngWarn = $('#rngWarn'), rngRestore = $('#rngRestore');
    var rngChargeTemp = $('#rngChargeTemp'), rngPoll = $('#rngPoll');

    rngAnim.addEventListener('input', function () {
      $('#lblAnim').textContent = parseFloat(rngAnim.value).toFixed(2) + 'x';
    });
    rngAnim.addEventListener('change', function () {
      var v = parseFloat(rngAnim.value).toFixed(2);
      $('#lblAnim').textContent = v + 'x';
      A.runSilent('anim ' + v, t('animScale'));
    });

    rngWarn.addEventListener('input', function () {
      $('#lblWarn').textContent = rngWarn.value + '°C';
    });
    rngWarn.addEventListener('change', function () {
      var w = parseInt(rngWarn.value, 10);
      var r = parseInt(rngRestore.value, 10);
      if (r <= w) {
        r = Math.min(50, w + 1);
        rngRestore.value = r;
        $('#lblRestore').textContent = r + '°C';
      }
      $('#lblWarn').textContent = w + '°C';
      A.runSilent('guardcfg ' + w + ' ' + r, t('warnTemp'));
    });

    rngRestore.addEventListener('input', function () {
      $('#lblRestore').textContent = rngRestore.value + '°C';
    });
    rngRestore.addEventListener('change', function () {
      var w = parseInt(rngWarn.value, 10);
      var r = parseInt(rngRestore.value, 10);
      if (r <= w) {
        r = Math.min(50, w + 1);
        rngRestore.value = r;
      }
      $('#lblRestore').textContent = r + '°C';
      A.runSilent('guardcfg ' + w + ' ' + r, t('restoreTemp'));
    });

    rngChargeTemp.addEventListener('input', function () {
      $('#lblChargeTemp').textContent = rngChargeTemp.value + '°C';
    });
    rngChargeTemp.addEventListener('change', function () {
      var state = A.getSwitch($('#swCharge')) ? 'on' : 'off';
      $('#lblChargeTemp').textContent = rngChargeTemp.value + '°C';
      A.runSilent('chargecfg ' + state + ' ' + rngChargeTemp.value, t('chargeTemp'));
    });

    rngPoll.addEventListener('input', function () {
      $('#lblPoll').textContent = rngPoll.value + 's';
    });
    rngPoll.addEventListener('change', function () {
      var state = A.status.auto ? 'on' : 'off';
      $('#lblPoll').textContent = rngPoll.value + 's';
      A.runSilent('autocfg ' + state + ' ' + rngPoll.value, t('autoPoll'));
    });

    // --- Gaming hub lists ---------------------------------------------------
    $('#btnAutoAdd').addEventListener('click', function () { openPicker('auto'); });
    $('#btnLibAdd').addEventListener('click', function () { openPicker('game'); });
    $('#btnFreezeAdd').addEventListener('click', function () { openPicker('freeze'); });
    $('#pickerClose').addEventListener('click', closePicker);
    $('#pickerBackdrop').addEventListener('click', closePicker);
    $('#pickerSearch').addEventListener('input', function (e) { renderPickerList(e.target.value); });
    $('#pickerList').addEventListener('click', function (e) {
      var row = e.target.closest ? e.target.closest('.picker-row') : null;
      if (!row) return;
      var pkg = row.getAttribute('data-pkg');
      if (pickerMode === 'game') {
        closePicker();
        openEditor(pkg, A.findPreset(pkg));
        return;
      }
      if (A.acting) return;
      var isAuto = pickerMode === 'auto';
      var list = isAuto ? A.lists.auto : A.lists.freeze;
      var on = list.indexOf(pkg) !== -1;
      var cmd = (isAuto ? 'auto-' : 'freeze-') + (on ? 'del ' : 'add ') + pkg;
      A.runSilent(cmd, isAuto ? t('autoProfile') : t('freezer')).then(function (res) {
        if (res === 'ok' || res === null) renderPickerList($('#pickerSearch').value);
      });
    });

    $('#autoList').addEventListener('click', function (e) {
      var btn = e.target.closest ? e.target.closest('[data-auto-del]') : null;
      if (!btn) return;
      A.runSilent('auto-del ' + btn.getAttribute('data-auto-del'), t('autoProfile'));
    });
    $('#freezeList').addEventListener('click', function (e) {
      var btn = e.target.closest ? e.target.closest('[data-freeze-del]') : null;
      if (!btn) return;
      A.runSilent('freeze-del ' + btn.getAttribute('data-freeze-del'), t('freezer'));
    });
    $('#libList').addEventListener('click', function (e) {
      var btn = e.target.closest ? e.target.closest('[data-edit]') : null;
      if (!btn) return;
      var pkg = btn.getAttribute('data-edit');
      openEditor(pkg, A.findPreset(pkg));
    });

    // --- Editor ------------------------------------------------------------
    $('#editorClose').addEventListener('click', closeEditor);
    $('#editorBackdrop').addEventListener('click', closeEditor);
    $('#modeSeg').addEventListener('click', function (e) {
      var btn = e.target.closest ? e.target.closest('button[data-mode]') : null;
      if (!btn) return;
      A.ed.mode = btn.getAttribute('data-mode');
      $all('#modeSeg button').forEach(function (b) { b.classList.toggle('active', b === btn); });
    });
    $('#edScale').addEventListener('input', setEdScaleLabel);
    $('#edLock').addEventListener('click', function () {
      A.setSwitch($('#edLock'), !A.getSwitch($('#edLock')));
    });
    $('#btnEditorSave').addEventListener('click', function () {
      var pkg = A.ed.pkg;
      if (!pkg) return;
      var active = document.querySelector('#modeSeg button.active');
      var mode = active ? active.getAttribute('data-mode') : 'performance';
      var val = parseFloat($('#edScale').value) || 0.8;
      var scale = val >= 0.999 ? 'disable' : val.toFixed(1);
      var lock = A.getSwitch($('#edLock')) ? '1' : '0';
      closeEditor();
      A.runAction('game-set ' + pkg + ' ' + mode + ' ' + scale + ' ' + lock, t('editTitle'));
    });
    $('#btnEditorDelete').addEventListener('click', function () {
      var pkg = A.ed.pkg;
      if (!pkg) return;
      if (!window.confirm(t('removeConfirm'))) return;
      closeEditor();
      A.runAction('game-del ' + pkg, t('editTitle'));
    });

    // --- Smart DNS ---------------------------------------------------------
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
      A.runAction('dns ' + id, t('smartDns'));
    });
    $('#btnDnsSave').addEventListener('click', function () {
      var host = ($('#dnsHost').value || '').trim();
      if (!/^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$/.test(host) || host.indexOf('..') !== -1) {
        A.toast(t('invalidHost'), 'err');
        return;
      }
      A.runAction('dns custom ' + host, t('smartDns'));
    });
    $('#btnPing').addEventListener('click', function () {
      var cur = ($('#dnsCurrent').textContent || '').trim();
      var host = cur === 'dns.adguard-dns.com' || cur === 'one.one.one.one' ? cur : '1.1.1.1';
      A.runAction('ping ' + host, t('testConn')).then(function () { A.refreshLatency(); });
    });
    $('#btnNetlab').addEventListener('click', function () {
      var btn = $('#btnNetlab');
      btn.disabled = true;
      A.runAction('netlab', t('latencyTitle')).then(function (res) {
        btn.disabled = false;
        A.refreshLatency();
        if (res === 'ok') A.toast(t('latencyDone'), 'ok');
      });
    });

    // --- Presets -----------------------------------------------------------
    $('#btnExport').addEventListener('click', function () {
      if (A.acting) return;
      A.setBusy(true);
      engine('export-preset').then(function (res) {
        A.setBusy(false);
        try {
          var obj = JSON.parse(LP.norm(res.stdout).trim());
          var pretty = JSON.stringify(obj, null, 2);
          A.lastExport = pretty;
          A.openSheet(t('exportTitle'), pretty, 'ok', true);
          A.toast(t('exportReady'), 'ok');
        } catch (e) {
          A.openSheet(t('exportTitle'), LP.norm(res.stdout), 'fail');
          A.toast(t('failed'), 'err');
        }
      }).catch(function (e) {
        A.setBusy(false);
        A.openSheet(t('exportTitle'), String(e), 'fail');
        A.toast(t('failed'), 'err');
      });
    });
    $('#sheetCopy').addEventListener('click', function () {
      copyText(A.lastExport).then(function () { A.toast(t('copyDone'), 'ok'); })
        .catch(function () { A.toast(t('copyFail'), 'err'); });
    });
    $('#sheetDownload').addEventListener('click', function () {
      try {
        var blob = new Blob([A.lastExport], { type: 'application/json' });
        var url = URL.createObjectURL(blob);
        var a = document.createElement('a');
        a.href = url;
        a.download = 'light-pulse-preset.json';
        document.body.appendChild(a);
        a.click();
        setTimeout(function () { URL.revokeObjectURL(url); if (a.parentNode) a.parentNode.removeChild(a); }, 800);
      } catch (e) { A.toast(t('failed'), 'err'); }
    });
    $('#btnImport').addEventListener('click', function () { $('#presetFile').click(); });
    $('#presetFile').addEventListener('change', function (e) {
      var f = e.target.files && e.target.files[0];
      e.target.value = '';
      if (!f) return;
      var reader = new FileReader();
      reader.onload = function () { importFromText(reader.result); };
      reader.readAsText(f);
    });

    $('#btnLogRefresh').addEventListener('click', function () {
      A.refreshInfoLog();
      A.toast(t('logRefresh'), 'ok');
    });
  }

  // -------------------------------------------------------------------------
  // Boot
  // -------------------------------------------------------------------------
  function applyStaticText() {
    $all('[data-i18n]').forEach(function (el) {
      var key = el.getAttribute('data-i18n');
      if (Object.prototype.hasOwnProperty.call(LP.T, key)) el.textContent = LP.T[key];
    });
    document.documentElement.lang = LP.LANG === 'id' ? 'id' : 'en';
    var ps = $('#pickerSearch');
    if (ps) ps.placeholder = t('searchPh');
  }

  function boot() {
    applyStaticText();
    A.renderStaticLists();
    bindEvents();
    initShortcut();
    LP.fetchApps().then(function (items) {
      if (items) {
        A.setApps(items);
        A.populateGameSelect();
        A.renderLibrary();
        A.renderLists();
      }
    });
    var loader = $('#app-loader');
    function hideLoader() {
      if (!loader || loader.classList.contains('hide')) return;
      loader.classList.add('hide');
      setTimeout(function () { loader.style.display = 'none'; }, 420);
    }
    var loaderFallback = setTimeout(hideLoader, 2500);
    A.refreshLive().then(function () {
      clearTimeout(loaderFallback);
      hideLoader();
    }, function () {
      clearTimeout(loaderFallback);
      hideLoader();
    });
    A.refreshHistory();
    A.refreshLatency();
    A.refreshInfoLog();

    setInterval(function () {
      if (document.visibilityState === 'visible' && !A.acting) A.refreshLive();
    }, 5000);
    setInterval(function () {
      if (document.visibilityState === 'visible' && !A.acting && A.activeTab() === 'home') A.refreshHistory();
    }, 30000);
    setInterval(function () {
      if (document.visibilityState === 'visible' && !A.acting && A.activeTab() === 'info') A.refreshInfoLog();
    }, 12000);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();
