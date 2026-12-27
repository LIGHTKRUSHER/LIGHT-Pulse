/* LIGHT Pulse WebUI - bridge, helpers, app list cache */
(function () {
  'use strict';

  var I18N = window.LP_I18N || { en: {}, id: {} };
  var LANG = (navigator.language || 'en').toLowerCase().indexOf('id') === 0 ? 'id' : 'en';
  var T = I18N[LANG] || I18N.en;

  function t(key) {
    return Object.prototype.hasOwnProperty.call(T, key) ? T[key] : key;
  }
  function $(sel) { return document.querySelector(sel); }
  function $all(sel) { return Array.prototype.slice.call(document.querySelectorAll(sel)); }
  function escapeHtml(s) {
    return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }
  function norm(s) {
    s = String(s == null ? '' : s);
    if (s.indexOf('\n') === -1 && s.indexOf('\\n') !== -1) s = s.replace(/\\n/g, '\n');
    return s;
  }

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

  function resolveModDir() {
    if (modDir) return modDir;
    try {
      if (window.ksu && typeof window.ksu.moduleInfo === 'function') {
        var raw = window.ksu.moduleInfo();
        var info = typeof raw === 'string' ? JSON.parse(raw || '{}') : raw;
        var v = info && (info.moduleDir || info.module_dir || info.dir || info.path);
        if (v && typeof v === 'object') v = v.path || v.absolutePath || v.file || v.value || '';
        if (Array.isArray(v)) v = v[0] || '';
        v = String(v || '').trim();
        if (v) {
          if (v.charAt(0) !== '/') v = '/' + v;
          v = v.replace(/\/+$/, '');
          if (/^\/[A-Za-z0-9._\/-]+$/.test(v)) modDir = v;
        }
      }
    } catch (e) { modDir = ''; }
    return modDir;
  }

  function run(cmd) {
    if (!bridge) {
      return Promise.resolve({ errno: 127, stdout: '', stderr: t('noBridge') });
    }
    resolveModDir();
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
  // App list cache (KSU / AxManager WebUI API, optional)
  // -------------------------------------------------------------------------
  var appsCache = null;
  var appsPending = null;
  var appMap = {};

  function normalizeIcon(icon) {
    if (!icon || typeof icon !== 'string') return '';
    if (icon.indexOf('data:image') === 0) return icon;
    if (icon.length > 64 && /^[A-Za-z0-9+/=]+$/.test(icon)) return 'data:image/png;base64,' + icon;
    return '';
  }

  function fetchApps() {
    if (appsCache) return Promise.resolve(appsCache);
    if (appsPending) return appsPending;
    appsPending = new Promise(function (resolve) {
      var api = window.ksu || window.Axeron || null;
      var listFn = api && (api.listPackages || (api.pm && api.pm.listPackages));
      var infoFn = api && (api.getPackagesInfo || (api.pm && api.pm.getPackagesInfo));
      if (!api || typeof listFn !== 'function') {
        appsPending = null;
        return resolve(null);
      }
      var listOwner = typeof api.listPackages === 'function' ? api : api.pm;
      var infoOwner = typeof api.getPackagesInfo === 'function' ? api : api.pm;
      setTimeout(function () {
        try {
          var raw = listFn.call(listOwner, 'user');
          var pkgs = typeof raw === 'string' ? JSON.parse(raw) : raw;
          if (!Array.isArray(pkgs)) pkgs = [];
          if (pkgs.length > 220) pkgs = pkgs.slice(0, 220);
          var infos = [];
          if (typeof infoFn === 'function') {
            var rawInfo = infoFn.call(infoOwner, JSON.stringify(pkgs));
            infos = typeof rawInfo === 'string' ? JSON.parse(rawInfo) : rawInfo;
          }
          if (!Array.isArray(infos)) infos = [];
          var items = [];
          for (var i = 0; i < infos.length; i++) {
            var it = infos[i];
            if (!it || !it.packageName || it.error) continue;
            if (!/^[A-Za-z0-9._]+$/.test(it.packageName)) continue;
            var item = {
              pkg: it.packageName,
              label: it.appLabel || it.packageName,
              icon: normalizeIcon(it.icon || it.iconBase64 || '')
            };
            items.push(item);
            appMap[item.pkg] = item;
          }
          items.sort(function (a, b) { return a.label.localeCompare(b.label); });
          appsCache = items;
          appsPending = null;
          resolve(items);
        } catch (e) {
          appsPending = null;
          resolve(null);
        }
      }, 25);
    });
    return appsPending;
  }

  function getAppLabel(pkg) {
    return appMap[pkg] ? appMap[pkg].label : pkg;
  }

  function hashHue(str) {
    var h = 0;
    for (var i = 0; i < str.length; i++) h = (h * 31 + str.charCodeAt(i)) % 360;
    return h;
  }

  function appIconHtml(pkg, label, cls) {
    var item = appMap[pkg];
    var icon = item && item.icon;
    if (!icon && window.__lpIcons && window.__lpIcons[pkg]) icon = window.__lpIcons[pkg];
    if (icon) {
      return '<span class="app-icon ' + (cls || '') + '"><img src="' + escapeHtml(icon) + '" alt=""></span>';
    }
    var text = String(label || pkg || '?').replace(/[^A-Za-z0-9]+/g, ' ').trim();
    var parts = text.split(/\s+/);
    var mono = '';
    if (parts.length >= 2) mono = parts[0].charAt(0) + parts[1].charAt(0);
    else mono = text.slice(0, 2);
    mono = (mono || '?').toUpperCase();
    var hue = hashHue(pkg || label || '?');
    var style = 'background:linear-gradient(140deg,hsl(' + hue + ',72%,58%),hsl(' + ((hue + 70) % 360) + ',72%,42%))';
    return '<span class="app-icon ' + (cls || '') + '" style="' + style + '">' + escapeHtml(mono) + '</span>';
  }

  function findShortcutApi() {
    var lists = [window.ksu, window.Axeron, window.ksu && window.ksu.utils, window.Axeron && window.Axeron.utils];
    for (var i = 0; i < lists.length; i++) {
      var api = lists[i];
      if (!api) continue;
      var names = ['createShortcut', 'addShortcut', 'requestAddShortcut'];
      for (var j = 0; j < names.length; j++) {
        if (typeof api[names[j]] === 'function') return api[names[j]].bind(api);
      }
    }
    return null;
  }

  window.LP = {
    LANG: LANG, T: T, t: t, $: $, $all: $all, escapeHtml: escapeHtml, norm: norm,
    bridge: bridge, run: run, engine: engine, parseJsonLine: parseJsonLine,
    fetchApps: fetchApps, appMap: appMap, getAppLabel: getAppLabel, appIconHtml: appIconHtml,
    findShortcutApi: findShortcutApi
  };
})();
