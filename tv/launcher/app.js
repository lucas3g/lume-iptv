// Lume (antigo Início) v3 — tela inicial para LG webOS no estilo do Free My TV (github.com/simbasjungles/free-my-tv), sem root.
//  - "Para você": três destaques do momento (TMDB), só dos serviços instalados na TV; abas Explorar, Filmes e Séries;
//  - prateleira de vidro com os apps; ↓ abre a gaveta (entradas HDMI, clima das próximas horas, nascer/pôr do sol, cotações);
//  - tema sempre escuro;
//  - protetor de tela com as fotos dos destaques e um relógio grande, depois de alguns minutos parado.
// webOS 5 = Chromium 68: sem flex gap, sem backdrop-filter; só transform/opacity animam.
(function () {
  'use strict';

  var CFG = window.CONFIG || {};
  var KEY = { LEFT: 37, UP: 38, RIGHT: 39, DOWN: 40, OK: 13, BACK: 461, ESC: 27 };
  var SELF = 'com.lucas.inicio';
  var $ = function (id) { return document.getElementById(id); };

  function store(k, v) {
    try { if (v === undefined) return JSON.parse(localStorage.getItem(k)); localStorage.setItem(k, JSON.stringify(v)); } catch (e) { return null; }
  }

  function luna(uri, params, cb) {
    try {
      var bridge = new PalmServiceBridge();
      bridge.onservicecallback = function (msg) { if (cb) cb(JSON.parse(msg)); };
      bridge.call(uri, JSON.stringify(params || {}));
    } catch (e) { if (cb) cb({ returnValue: false, errorText: String(e) }); }
  }

  function getJSON(url, headers, cb) {
    var x = new XMLHttpRequest();
    x.open('GET', url, true);
    x.timeout = 15000;
    for (var h in headers || {}) x.setRequestHeader(h, headers[h]);
    x.onload = function () {
      if (x.status !== 200) return cb(new Error('HTTP ' + x.status));
      try { cb(null, JSON.parse(x.responseText)); } catch (e) { cb(e); }
    };
    x.onerror = x.ontimeout = function () { cb(new Error('sem rede')); };
    x.send();
  }

  var toastTimer = null;
  window.Inicio = { toast: function (t, ms) { toast(t, ms); } };     // o timer e os lembretes avisam por aqui
  function toast(text, ms) {
    var t = $('toast');
    t.textContent = text;
    t.className = 'toast on';
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { t.className = 'toast'; }, ms || 2400);
  }

  function launch(id, name, params) {
    var req = { id: id };
    if (params) req.params = params;
    luna('luna://com.webos.applicationManager/launch', req, function (r) {
      if (!r.returnValue) toast((name || id) + ' não está instalado');
    });
  }

  function pad2(n) { return (n < 10 ? '0' : '') + n; }
  function hhmm(d) { return pad2(d.getHours()) + ':' + pad2(d.getMinutes()); }
  function longDate(d) {
    var s = d.toLocaleDateString('pt-BR', { weekday: 'long', day: 'numeric', month: 'long' });
    return s.charAt(0).toUpperCase() + s.slice(1);
  }

  // MARK: - Apps da prateleira

  // Ordem padrão (o resto vem depois, na ordem da LG). Cor de reserva para quando o ícone não carregar.
  var DEFAULT_APPS = [
    { id: 'netflix', name: 'Netflix' },
    { id: 'youtube.leanback.v4', name: 'YouTube' },
    { id: 'globoplaywebos', name: 'Globoplay' },
    { id: 'amazon', name: 'Prime Video' },
    { id: 'com.disney.disneyplus-prod', name: 'Disney+' },
    { id: 'com.wbd.stream', name: 'HBO Max' },
    { id: 'org.jellyfin.webos', name: 'Jellyfin' },
    { id: 'spotify-beehive', name: 'Spotify' }
  ];
  var KNOWN = {};
  DEFAULT_APPS.forEach(function (a, i) { a.rank = i; KNOWN[a.id] = a; });

  function shortName(t) { return String(t || '').split(' - ')[0].split(' – ')[0]; }

  function fromInstalled(list) {
    return list.filter(function (lp) { return lp.id && lp.id !== SELF && !/^com\.webos\.app\.hdmi\d/.test(lp.id); })
      .map(function (lp, i) {
        var k = KNOWN[lp.id];
        return { id: lp.id, name: k ? k.name : shortName(lp.title || lp.id), params: lp.params, rank: k ? k.rank : 100 + i };
      });
  }

  var INSTALLED = window.INSTALLED && window.INSTALLED.length ? window.INSTALLED : null;
  var apps = INSTALLED ? fromInstalled(INSTALLED) : DEFAULT_APPS.slice();
  var IPTV_APP = { id: 'iptv', name: 'TV e playlist', rank: -1 };     // o menu IPTV embutido, não um app da LG
  apps.unshift(IPTV_APP);
  var installedIds = {};
  apps.forEach(function (a) { installedIds[a.id] = true; });

  function sortApps() {
    var order = store('order') || [];
    function r(a) { var i = order.indexOf(a.id); return i < 0 ? (a === IPTV_APP ? -1 : 1000 + a.rank) : i; }
    apps.sort(function (a, b) { return r(a) - r(b); });
  }
  sortApps();

  function hashHue(id) { var h = 0; for (var k = 0; k < id.length; k++) h = (h * 31 + id.charCodeAt(k)) % 360; return h; }

  // Aparência de cada ícone, lida uma vez e guardada: { id: 'rgb(...)' } para ícone de marca (a cor da borda
  // preenche o bloco 5:3, sem faixas) ou { id: 'glyph' } para ícone do sistema transparente.
  var iconLook = store('iconLook') || {};
  var ICON_LOOK_VERSION = 2;
  if (iconLook._v !== ICON_LOOK_VERSION) iconLook = { _v: ICON_LOOK_VERSION };
  var saveLookTimer = null;

  function readLook(img) {
    try {
      var w = img.naturalWidth, h = img.naturalHeight;
      var c = document.createElement('canvas');
      c.width = w; c.height = h;
      var g = c.getContext('2d');
      g.drawImage(img, 0, 0);
      // borda esquerda e direita, no meio da altura (os cantos podem ser arredondados)
      var l = g.getImageData(1, h >> 1, 1, 1).data, r = g.getImageData(w - 2, h >> 1, 1, 1).data;
      if (l[3] < 250 || r[3] < 250) return 'glyph';
      return 'rgb(' + l[0] + ',' + l[1] + ',' + l[2] + ')';
    } catch (e) { return null; }    // canvas bloqueado: fica a cor derivada do id
  }

  function applyLook(t, look, hue) {
    if (look === 'glyph') {
      t.className = t.className.indexOf('sel') >= 0 ? 'tile glyph sel' : 'tile glyph';
      t.style.background = 'linear-gradient(160deg, #3A3D44 0%, #1C1D21 100%)';   // grafite igual para todos os ícones da LG
    } else if (look) t.style.background = look;
  }

  var tiles = [];
  var sel = 0;
  var PITCH = 258, VISIBLE = 7;     // 210 de bloco + 48 de espaço; 7 cabem na barra
  var railFirst = 0;
  var railEl = $('rail'), appnameEl = $('appname');

  function buildShelf() {
    var frag = document.createDocumentFragment();
    tiles = [];
    apps.forEach(function (a, i) {
      var t = document.createElement('div');
      var hue = hashHue(a.id);
      t.className = 'tile';
      t.style.left = (i * PITCH) + 'px';
      if (a === IPTV_APP) {
        t.className = 'tile iptv';
        t.innerHTML = '<svg width="44" height="44" viewBox="0 0 24 24" fill="none" stroke="#FFF" stroke-width="1.8" stroke-linecap="round"><rect x="3" y="5" width="18" height="12" rx="2"/><path d="M8 21h8M12 17v4"/></svg>TV e playlist';
        t.addEventListener('click', function () { selectApp(i); openApp(a); });
        tiles.push(t);
        frag.appendChild(t);
        return;
      }
      t.style.background = 'hsl(' + hue + ',45%,22%)';
      var img = new Image();
      img.decoding = 'async';
      if (iconLook[a.id]) applyLook(t, iconLook[a.id], hue);
      else img.onload = function () {
        var look = readLook(img);
        if (!look) return;
        iconLook[a.id] = look;
        applyLook(t, look, hue);
        clearTimeout(saveLookTimer);
        saveLookTimer = setTimeout(function () { store('iconLook', iconLook); }, 1000);
      };
      img.onerror = function () {
        var b = document.createElement('b');
        b.textContent = a.name.slice(0, 2);
        b.style.color = 'hsl(' + hue + ',85%,80%)';
        if (img.parentNode) t.replaceChild(b, img);
      };
      img.src = 'icons/' + a.id + '.png';
      t.appendChild(img);
      t.addEventListener('click', function () { selectApp(i); openApp(a); });
      tiles.push(t);
      frag.appendChild(t);
    });
    railEl.innerHTML = '';
    railEl.appendChild(frag);
  }

  function openApp(a) { saveSel(); if (a === IPTV_APP) return openMenu({ view: 'live' }); launch(a.id, a.name, a.params); }

  // Menu IPTV por cima do launcher; ao fechar, o foco volta para onde estava
  function openMenu(opts) {
    var from = zone;
    wakeFromSaver();
    opts.onClose = function () { zone = from; refreshPins(); paintFocus(); };
    Menu.setRecs(picksOn() ? recs.list : []);
    Menu.open(opts);
  }

  // a posição na prateleira é gravada só quando para de mexer (localStorage é síncrono)
  var selTimer = null;
  function saveSel() { clearTimeout(selTimer); store('selId', apps[sel].id); }

  function selectApp(i) {
    i = Math.max(0, Math.min(apps.length - 1, i));
    if (i === sel && tiles[sel].classList.contains('sel')) return;
    if (tiles[sel]) tiles[sel].classList.remove('sel');
    sel = i;
    tiles[sel].classList.add('sel');
    clearTimeout(selTimer);
    selTimer = setTimeout(saveSel, 800);
    var first = railFirst;
    if (sel < railFirst) railFirst = sel;
    if (sel > railFirst + VISIBLE - 1) railFirst = sel - VISIBLE + 1;
    if (railFirst !== first || !railEl.style.transform) railEl.style.transform = 'translate3d(' + (-railFirst * PITCH) + 'px,0,0)';
    appnameEl.textContent = apps[sel].name;
  }

  function pinApp() {
    var a = apps[sel];
    apps.splice(sel, 1);
    apps.unshift(a);
    store('order', apps.map(function (x) { return x.id; }));
    buildShelf();
    railFirst = 0;
    sel = 0;
    railEl.style.transform = '';
    selectApp(0);
    saveSel();
    paintFocus();
    toast(a.name + ' fixado no começo');
  }

  // MARK: - Clima, sol e cotações (Open-Meteo e Binance, sem chave)

  var CUR = String(CFG.currency || 'BRL').toUpperCase();
  var QUOTE = CUR === 'USD' ? 'USDT' : CUR;
  var SYMBOL = { BRL: 'R$', USD: 'US$', EUR: '€' }[CUR] || CUR + ' ';
  var COINS = [['BTC', 'Bitcoin'], ['ETH', 'Ethereum'], ['SOL', 'Solana']];
  if (CUR === 'BRL') COINS.push(['USDT', 'Dólar']);

  var weather = store('weather');     // { at, lat, lon, data }
  if (weather && (weather.lat !== CFG.latitude || weather.lon !== CFG.longitude)) weather = null;   // trocou de cidade
  var prices = store('prices');       // { at, list: [{sym, price, change}] }

  function refreshWeather(force) {
    if (!force && weather && Date.now() - weather.at < 30 * 60000 && Date.now() >= weather.at) return;
    if (CFG.latitude == null) return;
    var url = 'https://api.open-meteo.com/v1/forecast?latitude=' + CFG.latitude + '&longitude=' + CFG.longitude +
      '&current=temperature_2m,weather_code,is_day&daily=temperature_2m_max,temperature_2m_min,sunrise,sunset' +
      '&hourly=temperature_2m,weather_code,is_day&timezone=auto&forecast_days=2';
    getJSON(url, null, function (err, d) {
      if (err) return;
      weather = { at: Date.now(), lat: CFG.latitude, lon: CFG.longitude, data: d };
      store('weather', weather);
      paintInfo();
    });
  }

  function refreshPrices() {
    if (prices && Date.now() - prices.at < 5 * 60000 && Date.now() >= prices.at) return;
    var syms = COINS.map(function (c) { return '%22' + c[0] + QUOTE + '%22'; }).join(',');
    getJSON('https://api.binance.com/api/v3/ticker/24hr?type=MINI&symbols=%5B' + syms + '%5D', null, function (err, list) {
      if (err || !list || !list.length) return;
      var out = COINS.map(function (c) {
        for (var i = 0; i < list.length; i++) {
          if (list[i].symbol === c[0] + QUOTE) {
            var last = +list[i].lastPrice, open = +list[i].openPrice;
            return { sym: c[0], name: c[1], price: last, change: open ? (last - open) / open * 100 : 0 };
          }
        }
        return null;
      }).filter(Boolean);
      prices = { at: Date.now(), list: out };
      store('prices', prices);
      paintInfo();
    });
  }

  // "R$ 612 mil", "R$ 21,4 mil", "R$ 1.050", "R$ 5,42"
  function money(v) {
    if (v >= 100000) return SYMBOL + ' ' + Math.round(v / 1000) + ' mil';
    if (v >= 10000) return SYMBOL + ' ' + (v / 1000).toFixed(1).replace('.', ',') + ' mil';
    if (v >= 100) return SYMBOL + ' ' + Math.round(v).toLocaleString('pt-BR');
    return SYMBOL + ' ' + v.toFixed(2).replace('.', ',');
  }

  function wKind(code) {
    if (code <= 1) return 'clear';
    if (code <= 3) return 'cloud';
    if (code === 45 || code === 48) return 'fog';
    if (code >= 95) return 'storm';
    if ((code >= 71 && code <= 77) || code === 85 || code === 86) return 'snow';
    return 'rain';
  }
  var W_DESC = { clear: 'Céu limpo', cloud: 'Nublado', fog: 'Neblina', rain: 'Chuva', snow: 'Neve', storm: 'Tempestade' };

  function wIcon(code, day, size) {
    var k = wKind(code), s = size || 30;
    var o = '<svg width="' + s + '" height="' + s + '" viewBox="0 0 24 24" fill="none" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">';
    var cloud = '<path d="M7 18h10a4 4 0 0 0 0-8 5.5 5.5 0 0 0-10.6 1.5A3.3 3.3 0 0 0 7 18z"/>';
    if (k === 'clear') o += day ? '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>'
      : '<path d="M20 14.5A8 8 0 0 1 9.5 4 8 8 0 1 0 20 14.5z"/>';
    else if (k === 'cloud') o += cloud;
    else if (k === 'fog') o += '<path d="M4 9h16M3 13h18M5 17h14"/>';
    else if (k === 'rain') o += '<path d="M7 15h10a4 4 0 0 0 0-8 5.5 5.5 0 0 0-10.6 1.5A3.3 3.3 0 0 0 7 15z"/><path d="M9 18l-1 3M13 18l-1 3M17 18l-1 3"/>';
    else if (k === 'snow') o += '<path d="M7 15h10a4 4 0 0 0 0-8 5.5 5.5 0 0 0-10.6 1.5A3.3 3.3 0 0 0 7 15z"/><path d="M9 19h.01M13 20h.01M17 19h.01"/>';
    else o += '<path d="M7 15h10a4 4 0 0 0 0-8 5.5 5.5 0 0 0-10.6 1.5A3.3 3.3 0 0 0 7 15z"/><path d="M12.5 15l-2 4h3l-2 4"/>';
    return o + '</svg>';
  }

  function sunTimes() {
    var d = weather && weather.data && weather.data.daily;
    if (!d || !d.sunrise) return null;
    var today = new Date();
    var key = today.getFullYear() + '-' + pad2(today.getMonth() + 1) + '-' + pad2(today.getDate());
    var i = d.time.indexOf(key);
    if (i < 0) i = 0;
    return { rise: new Date(d.sunrise[i]), set: new Date(d.sunset[i]), max: d.temperature_2m_max[i], min: d.temperature_2m_min[i] };
  }

  function nextHours(n) {
    var h = weather && weather.data && weather.data.hourly;
    if (!h) return [];
    var out = [], now = Date.now();
    for (var i = 0; i < h.time.length && out.length < n; i++) {
      var t = new Date(h.time[i]);
      if (t.getTime() > now) out.push({ t: t, temp: h.temperature_2m[i], code: h.weather_code[i], day: !!h.is_day[i] });
    }
    return out;
  }

  function paintStatus() {
    var parts = ['<b>' + hhmm(new Date()) + '</b>'], zz = Sleep.badge(24);
    if (zz) parts.push('<span>' + zz + '</span>');
    var cur = weather && weather.data && weather.data.current;
    if (cur) parts.push('<span>' + wIcon(cur.weather_code, !!cur.is_day, 28) + Math.round(cur.temperature_2m) + '°</span>');
    (prices ? prices.list : []).slice(0, 2).forEach(function (p) { parts.push('<span>' + (p.sym === 'BTC' ? '₿ ' : 'Ξ ') + money(p.price).replace(SYMBOL + ' ', '') + '</span>'); });
    var html = parts.join('');
    if (html !== statusHTML) { statusHTML = html; statusEl.innerHTML = html; }   // só repinta se mudou
  }
  var statusHTML = '', statusEl = $('status');
  document.addEventListener('sleepchange', function () { paintStatus(); });

  function weatherHTML() {
    var cur = weather && weather.data && weather.data.current, s = sunTimes();
    if (!cur) return '<div class="info-box"><div class="lbl">' + (CFG.city || 'Clima') + '</div><div class="desc">Carregando a previsão…</div></div>';
    var hours = nextHours(6).map(function (h) {
      return '<div class="hour">' + pad2(h.t.getHours()) + 'h' + wIcon(h.code, h.day, 34) + '<b>' + Math.round(h.temp) + '°</b></div>';
    }).join('');
    return '<div class="info-box"><div class="lbl">' + (CFG.city || 'Clima') + '</div>' +
      '<div style="display:flex;align-items:center;margin-top:14px"><div class="temp">' + Math.round(cur.temperature_2m) + '°</div>' +
      '<div style="margin-left:28px"><div style="font-size:30px;font-weight:600">' + W_DESC[wKind(cur.weather_code)] + '</div>' +
      (s ? '<div class="desc">Máx. ' + Math.round(s.max) + '° · Mín. ' + Math.round(s.min) + '°</div>' : '') + '</div></div>' +
      '<div class="hours">' + hours + '</div></div>';
  }

  function sunHTML() {
    var s = sunTimes();
    return '<div class="info-box"><div class="lbl">Nascer do sol</div><div class="sun">' + (s ? hhmm(s.rise) : '--:--') + '</div>' +
      '<div class="lbl">Pôr do sol</div><div class="sun">' + (s ? hhmm(s.set) : '--:--') + '</div></div>';
  }

  function coinsHTML() {
    var rows = (prices ? prices.list : []).map(function (p) {
      var up = p.change >= 0;
      return '<div class="coin"><span>' + p.name + '</span><b>' + money(p.price) + '</b><em class="' + (up ? 'up' : 'down') + '">' +
        (up ? '+' : '−') + Math.abs(p.change).toFixed(1).replace('.', ',') + '%</em></div>';
    }).join('');
    return '<div class="info-box"><div class="lbl" style="margin-bottom:16px">Cotações · 24 h</div>' + (rows || '<div class="desc">Carregando…</div>') + '</div>';
  }

  function paintInfo() {
    paintStatus();
    $('dcWeather').innerHTML = weatherHTML();
    $('dcSun').innerHTML = sunHTML();
    $('dcCoins').innerHTML = coinsHTML();
    if (!picksOn()) paintCards();
  }

  // MARK: - Destaques (TMDB): o que está em alta na semana e lançamentos, só dos serviços instalados

  var TMDB = 'https://api.themoviedb.org/3';
  var IMG = 'https://image.tmdb.org/t/p/';
  var TMDB_KEY = String(CFG.tmdb_key || '').trim();
  var REGION = String(CFG.tmdb_region || 'BR').toUpperCase();
  var CACHE_VERSION = 2;      // 2: destaques guardam pôster, título original e ano (cruzamento com a playlist)
  // Nome do serviço no TMDB (pedaço, minúsculo) → app da LG. A ordem importa ("Paramount Plus Apple TV Channel").
  var SERVICES = [
    ['netflix', 'netflix', 'Netflix'],
    ['amazon prime', 'amazon', 'Prime Video'],
    ['prime video', 'amazon', 'Prime Video'],
    ['disney', 'com.disney.disneyplus-prod', 'Disney+'],
    ['globoplay', 'globoplaywebos', 'Globoplay'],
    ['paramount', 'com.pplus.webapp.prod-intl', 'Paramount+'],
    ['hbo max', 'com.wbd.stream', 'HBO Max'],
    ['max', 'com.wbd.stream', 'HBO Max'],
    ['apple tv', 'com.apple.appletv', 'Apple TV'],
    ['crunchyroll', 'crunchyroll', 'Crunchyroll']
  ];

  function service(name) {
    var n = String(name || '').toLowerCase();
    for (var i = 0; i < SERVICES.length; i++) {
      var s = SERVICES[i];
      if ((s[0] === 'max' ? n === 'max' || n.indexOf('max ') === 0 : n.indexOf(s[0]) >= 0) && installedIds[s[1]]) return s;
    }
    return null;
  }

  function tmdb(path, cb) {
    var v4 = TMDB_KEY.length > 40;      // o "API Read Access Token" é um JWT longo; a "API Key" tem 32 caracteres
    var url = TMDB + path + (v4 ? '' : (path.indexOf('?') < 0 ? '?' : '&') + 'api_key=' + encodeURIComponent(TMDB_KEY));
    getJSON(url, v4 ? { Authorization: 'Bearer ' + TMDB_KEY } : null, cb);
  }

  function day(offset) {
    var d = new Date(Date.now() + offset * 86400000);
    return d.getFullYear() + '-' + pad2(d.getMonth() + 1) + '-' + pad2(d.getDate());
  }

  var GENRE = {};   // vem em pt-BR do próprio TMDB
  var recs = store('recs');      // { v, at, list: [pick] }
  if (!recs || recs.v !== CACHE_VERSION) recs = null;
  var fetching = false, recsError = '';

  // Executa tarefas assíncronas com no máximo n ao mesmo tempo
  function pool(items, n, work, done) {
    var i = 0, active = 0, left = items.length;
    if (!left) return done();
    function next() {
      while (active < n && i < items.length) {
        active++;
        work(items[i++], function () { active--; left--; if (!left) done(); else next(); });
      }
    }
    next();
  }

  function details(p, cb) {
    tmdb('/' + p.kind + '/' + p.id + '?language=pt-BR&append_to_response=watch/providers', function (err, o) {
      if (err || !o) return cb();
      var parts = [];
      if (p.kind === 'tv') parts.push('Série');
      if (o.genres && o.genres.length) parts.push(o.genres[0].name);
      if (p.kind === 'movie' && o.runtime) parts.push(o.runtime >= 60 ? Math.floor(o.runtime / 60) + ' h ' + (o.runtime % 60) + ' min' : o.runtime + ' min');
      if (p.kind === 'tv' && o.number_of_seasons) parts.push(o.number_of_seasons === 1 ? '1 temporada' : o.number_of_seasons + ' temporadas');
      var wp = o['watch/providers'] && o['watch/providers'].results && o['watch/providers'].results[REGION];
      var flat = (wp && wp.flatrate) || [];
      for (var i = 0; i < flat.length && !p.app; i++) {
        var s = service(flat[i].provider_name);
        if (s) { p.app = s[1]; p.service = s[2]; }
      }
      if (p.service) parts.push(p.service);
      p.meta = parts.join(' · ');
      cb();
    });
  }

  function toPick(o, kind) {
    if (!o.backdrop_path) return null;
    return { id: o.id, kind: kind, title: o.title || o.name, backdrop: o.backdrop_path, overview: o.overview || '',
      poster: o.poster_path || '', orig: o.original_title || o.original_name || '', year: String(o.release_date || o.first_air_date || '').slice(0, 4) };
  }

  function refreshRecs() {
    if (!TMDB_KEY || fetching) return;
    if (recs && recs.list.length && Date.now() - recs.at < 6 * 3600000 && Date.now() >= recs.at && recs.region === REGION) return;
    fetching = true;
    var hot = { movie: [], tv: [] }, fresh = { movie: [], tv: [] };
    // 1. em alta na semana (os detalhes dizem em qual serviço está)
    var lists = ['movie', 'tv'];
    var got = 0;
    lists.forEach(function (kind) {
      tmdb('/trending/' + kind + '/week?language=pt-BR', function (err, r) {
        var cands = ((r && r.results) || []).slice(0, 20).map(function (o) { return toPick(o, kind); }).filter(Boolean);
        pool(cands, 4, details, function () {
          hot[kind] = cands;
          if (++got === 4) finish();
        });
      });
    });
    // 2. lançamentos nos serviços da TV: filmes do último ano e séries com episódio novo nos últimos 3 meses
    tmdb('/watch/providers/movie?language=pt-BR&watch_region=' + REGION, function (err, r) {
      var ids = [];
      ((r && r.results) || []).forEach(function (o) { if (service(o.provider_name)) ids.push(o.provider_id); });
      if (!ids.length) { got += 2; if (got === 4) finish(); return; }
      var common = '&language=pt-BR&watch_region=' + REGION + '&with_watch_monetization_types=flatrate&include_adult=false' +
        '&sort_by=popularity.desc&with_watch_providers=' + encodeURIComponent(ids.join('|'));
      [['movie', '/discover/movie?vote_count.gte=30&primary_release_date.gte=' + day(-365) + '&primary_release_date.lte=' + day(0)],
       ['tv', '/discover/tv?vote_count.gte=20&air_date.gte=' + day(-90) + '&air_date.lte=' + day(0)]].forEach(function (q) {
        tmdb(q[1] + common, function (err2, r2) {
          var cands = ((r2 && r2.results) || []).slice(0, 12).map(function (o) { return toPick(o, q[0]); }).filter(Boolean);
          pool(cands, 4, details, function () {
            fresh[q[0]] = cands;
            if (++got === 4) finish();
          });
        });
      });
    });

    // fica o que dá para ver: na playlist (toca aqui) ou num serviço instalado (abre o app)
    // os destaques dos apps aparecem já; os da playlist entram quando as listas chegarem (a 1ª vez baixa ~15 MB)
    function finish() {
      merge();
      IPTV.matchAll(hot.movie.concat(hot.tv, fresh.movie, fresh.tv), function () { setsKey = ''; merge(); });
    }
    function keep(l) { return l.filter(function (p) { return p.iptv || p.app; }); }

    function merge() {
      var out = [], seen = {};
      function alt(a, b) {
        a = keep(a); b = keep(b);
        for (var i = 0; i < Math.max(a.length, b.length) && out.length < 30; i++) {
          [a[i], b[i]].forEach(function (p) { if (p && !seen[p.kind + p.id]) { seen[p.kind + p.id] = 1; out.push(p); } });
        }
      }
      alt(hot.movie, hot.tv);
      alt(fresh.movie, fresh.tv);
      fetching = false;
      if (!out.length) { recsError = 'O TMDB não respondeu com destaques dos seus apps.'; paintCards(); return; }
      recsError = '';
      recs = { v: CACHE_VERSION, at: Date.now(), region: REGION, list: out };
      store('recs', recs);
      Menu.setRecs(recs.list);
      paintCards();
      if (saverOn) nextSlide();
    }
  }

  function picksOn() { return !!(TMDB_KEY && recs && recs.list.length); }

  function franchise(t) {
    t = String(t || '').toLowerCase();
    var cut = t.indexOf(':'); if (cut < 0) cut = t.indexOf(' - ');
    return (cut > 0 ? t.slice(0, cut) : t).trim();
  }

  // Três por hora para a aba, nunca dois da mesma franquia
  function current(kind) {
    if (!picksOn()) return [];
    var list = recs.list.filter(function (p) { return !kind || p.kind === kind; });
    if (!list.length) return [];
    var hour = Math.floor(Date.now() / 3600000), out = [], seen = {};
    for (var i = 0; i < list.length && out.length < 3; i++) {
      var p = list[(hour * 3 + i) % list.length], f = franchise(p.title);
      if (!seen[f]) { seen[f] = 1; out.push(p); }
    }
    return out;
  }

  function period() {
    var h = new Date().getHours();
    return h >= 5 && h < 12 ? 'PARA ESTA MANHÃ' : h >= 12 && h < 18 ? 'PARA ESTA TARDE' : 'PARA ESTA NOITE';
  }

  // MARK: - Tela

  var tabKind = '';
  var shown = [];          // destaques na tela
  var cardIdx = 0;
  // Fundo: a foto do destaque, borrada. O blur é calculado UMA vez por foto num canvas pequeno e guardado;
  // trocar de aba ou de cartão só faz o cross-fade de opacidade entre camadas prontas. (Medido na TV: o filter: blur
  // ao vivo numa foto nova travava 0,3–1,5 s a cada troca.)
  var SKY_W = 255, SKY_H = 150, SKY_BLUR = 4.5;      // 2040x1200 / 8; 4,5 px aqui = 36 px na tela
  var plainSky = $('skyA'), skyLayer = plainSky, skyUrl = null;
  var skyCanvas = {}, skyOrder = [], skyWait = {}, prevSky = null;

  // cache dos 8 fundos usados por último (mostrar de novo conta como uso)
  function touchSky(url) { var i = skyOrder.indexOf(url); if (i >= 0) { skyOrder.splice(i, 1); skyOrder.push(url); } }

  function blurredSky(url, cb) {
    if (skyCanvas[url]) { touchSky(url); return cb(skyCanvas[url]); }
    if (skyWait[url]) return skyWait[url].push(cb);     // já está baixando: espera a mesma foto, sem baixar duas vezes
    skyWait[url] = [cb];
    var im = new Image();
    im.onerror = function () { delete skyWait[url]; };
    im.onload = function () {
      var cbs = skyWait[url] || [];
      delete skyWait[url];
      var c = document.createElement('canvas');
      c.width = SKY_W; c.height = SKY_H;
      c.className = 'sky';
      var g = c.getContext('2d');
      // cobre o canvas mantendo a proporção da foto
      var k = Math.max(SKY_W / im.naturalWidth, SKY_H / im.naturalHeight);
      var w = im.naturalWidth * k, h = im.naturalHeight * k;
      if ('filter' in g) { g.filter = 'blur(' + SKY_BLUR + 'px)'; g.drawImage(im, (SKY_W - w) / 2 - 12, (SKY_H - h) / 2 - 12, w + 24, h + 24); }
      else {    // sem ctx.filter: reduzir e ampliar também borra
        var t = document.createElement('canvas'); t.width = 32; t.height = 19;
        t.getContext('2d').drawImage(im, 0, 0, 32, 19);
        g.drawImage(t, 0, 0, SKY_W, SKY_H);
      }
      plainSky.parentNode.insertBefore(c, plainSky.nextSibling);
      skyCanvas[url] = c;
      skyOrder.push(url);
      // guarda no máximo 8 fundos prontos; nunca o que aparece nem o que ainda está saindo com fade
      while (skyOrder.length > 8) {
        var k = -1;
        for (var j = 0; j < skyOrder.length && k < 0; j++) if (skyCanvas[skyOrder[j]] !== skyLayer && skyCanvas[skyOrder[j]] !== prevSky) k = j;
        if (k < 0) break;
        var old = skyOrder.splice(k, 1)[0], oc = skyCanvas[old];
        if (oc && oc.parentNode) oc.parentNode.removeChild(oc);
        delete skyCanvas[old];
      }
      cbs.forEach(function (f) { f(c); });
    };
    im.src = url;
  }

  function preloadSky(url) { blurredSky(url, function () {}); }

  function paintSky(url) {
    if (url === skyUrl) return;
    skyUrl = url;
    if (!url) return showSky(plainSky);
    blurredSky(url, function (c) { if (skyUrl === url) showSky(c); });
  }

  function showSky(layer) {
    if (layer === skyLayer) return;
    layer.classList.add('on');
    skyLayer.classList.remove('on');
    prevSky = skyLayer;
    skyLayer = layer;
  }

  // Sem destaques do TMDB as abas de Filmes e Séries somem, mas Fixados continua (as séries fixadas não dependem do TMDB)
  function paintTabs(on) {
    var pins = IPTV.pins().length > 0;
    $('tabs').style.display = on || pins ? '' : 'none';
    tabEls.forEach(function (t) { var k = t.getAttribute('data-kind'); t.style.display = on || k === '' || k === 'pins' ? '' : 'none'; });
    tabEls[0].textContent = on ? 'Explorar' : 'Início';
    if (!on && (tabKind !== 'pins' || !pins)) tabKind = '';
    tabEls.forEach(function (t) { t.classList.toggle('on', t.getAttribute('data-kind') === tabKind); });
  }

  function paintCards() {
    var box = cardsEl;
    var on = picksOn();
    if (focusedEl && focusedEl.classList.contains('card')) dropFocus();
    paintTabs(on);
    $('title').textContent = on ? 'Para você' : greeting();
    box.className = 'cards' + (on ? '' : ' info');
    if (!on) {
      // a fileira de Fixados é reaproveitada se nada mudou (isto roda de novo a cada atualização do clima)
      var keepPins = sets.pins && pinsKey === JSON.stringify(IPTV.pins()) ? sets.pins : null;
      shown = [];
      setsKey = '';
      sets = {};
      activeSet = null;
      box.innerHTML = '';
      var c0 = '<div class="card c0"><div class="ph"><div class="info-box"><div class="big-time" id="bigTime">' + hhmm(new Date()) + '</div>' +
        '<div class="big-date">' + longDate(new Date()) + '</div></div></div></div>';
      var c1 = '<div class="card c1"><div class="ph">' + sunHTML() + '</div></div>';
      var cur = weather && weather.data && weather.data.current;
      var c2 = '<div class="card c2"><div class="ph"><div class="info-box"><div class="lbl">' + (CFG.city || 'Clima') + '</div>' +
        (cur ? '<div style="margin:30px 0 10px">' + wIcon(cur.weather_code, !!cur.is_day, 80) + '</div><div class="temp">' + Math.round(cur.temperature_2m) + '°</div><div class="desc">' + W_DESC[wKind(cur.weather_code)] + '</div>' : '<div class="desc">Carregando…</div>') +
        '</div></div></div>';
      var info = document.createElement('div');
      info.className = 'cardset';
      info.innerHTML = c0 + c1 + c2 + '<div class="note">' + (TMDB_KEY ? (recsError || 'Buscando destaques dos seus apps…') : 'Destaques de filmes e séries: coloque sua chave TMDB no config.json e rode node tv.js inicio') + '</div>';
      box.appendChild(info);
      sets[''] = info;
      setPicks[''] = [];
      if (keepPins) { keepPins.classList.remove('on'); sets.pins = keepPins; box.appendChild(keepPins); }
      else buildPinSet();
      showSet(tabKind);
      return;
    }
    buildSets();
    showSet(tabKind);
  }

  // Monta Explorar, Filmes e Séries de uma vez. As fotos são baixadas e decodificadas antes (img.decode), então a
  // troca de aba não espera rede nem trava decodificando imagem grande.
  var sets = {}, setPicks = {}, setsKey = '', activeSet = null;
  var KINDS = ['', 'movie', 'tv'];

  function buildSets() {
    var key = Math.floor(Date.now() / 3600000) + '|' + recs.at;      // muda a cada hora ou lista nova
    if (key === setsKey && sets[''] && sets[''].parentNode === cardsEl) return;
    setsKey = key;
    cardsEl.innerHTML = '';
    activeSet = null;
    KINDS.forEach(function (kind) {
      var list = current(kind), set = document.createElement('div');
      set.className = 'cardset';
      list.forEach(function (p, i) {
        var c = document.createElement('div');
        c.className = 'card c' + i + (p.iptv ? '' : ' out');
        c.innerHTML = '<div class="ph"><img alt="">' + (i === 0 ? '<div class="kick"></div>' : '') + badgeHTML(p, i) + '</div><div class="t"></div>' + (i === 0 ? '<div class="m"></div>' : '');
        var img = c.querySelector('img');
        img.decoding = 'async';
        img.src = IMG + (i === 0 ? 'w1280' : 'w780') + p.backdrop;
        if (img.decode) img.decode().catch(function () {});
        if (i === 0) { c.querySelector('.kick').textContent = period(); c.querySelector('.m').textContent = p.meta || ''; }
        c.querySelector('.t').textContent = p.title;
        c.addEventListener('click', function () { openPick(p); });
        set.appendChild(c);
      });
      if (list[0]) preloadSky(IMG + 'w300' + list[0].backdrop);
      sets[kind] = set;
      setPicks[kind] = list;
      cardsEl.appendChild(set);
    });
    buildPinSet();
  }

  // Aba Fixados: as séries fixadas no detalhe (menu IPTV), em pôsteres numa fileira que rola com ←/→
  var PIN_PITCH = 335, PIN_VISIBLE = 5, pinsKey = null;

  function pinPicks() {
    return IPTV.pins().map(function (p) {
      return { title: p.name, iptv: { kind: p.kind, id: p.id }, sky: p.img ? IPTV.small(p.img, 'w300') : null, poster: p.poster || p.img };
    });
  }

  function buildPinSet() {
    var list = pinPicks(), set = document.createElement('div'), row = document.createElement('div');
    pinsKey = JSON.stringify(IPTV.pins());
    set.className = 'cardset pins';
    row.className = 'pinrow';
    list.forEach(function (p, i) {
      var c = document.createElement('div');
      c.className = 'card pc';
      c.style.left = (i * PIN_PITCH) + 'px';
      c.innerHTML = '<div class="ph">' + (p.poster ? '<img alt="">' : '') + '</div><div class="t"></div>';
      if (p.poster) { var img = c.querySelector('img'); img.decoding = 'async'; img.src = IPTV.small(p.poster, 'w342'); }
      c.querySelector('.t').textContent = p.title;
      c.addEventListener('click', function () { openPick(p); });
      row.appendChild(c);
    });
    if (!list.length) row.innerHTML = '<div class="note">Abra uma série em TV e playlist e escolha “Fixar no início”.</div>';
    set.appendChild(row);
    set._row = row;
    var old = sets.pins;
    sets.pins = set;
    setPicks.pins = list;
    if (old && old.parentNode) {
      old.parentNode.replaceChild(set, old);
      if (activeSet === old) { activeSet = null; if (tabKind === 'pins') showSet('pins'); }
    } else cardsEl.appendChild(set);
  }

  // depois do menu: a aba acompanha o que foi fixado ou desafixado
  function refreshPins() {
    if (JSON.stringify(IPTV.pins()) === pinsKey) return;
    if (!picksOn()) return paintCards();      // a aba Fixados pode ter aparecido ou sumido
    paintTabs(true);
    buildPinSet();
  }

  function skyOf(p) { return !p ? null : p.sky !== undefined ? p.sky : IMG + 'w300' + p.backdrop; }

  // fileira de Fixados: rola para manter o pôster em foco visível
  function scrollPins() {
    var row = activeSet && activeSet._row;
    if (!row) return;
    var first = Math.max(0, Math.min(cardIdx - 2, shown.length - PIN_VISIBLE));
    row.style.transform = 'translate3d(' + (-first * PIN_PITCH) + 'px,0,0)';
    for (var i = 0; i < row.children.length; i++) row.children[i].classList.toggle('gone', i < first);   // não sobra pedaço na margem
  }

  var PLAY_SVG = '<svg width="16" height="16" viewBox="0 0 24 24"><path d="M7 4l13 8-13 8z" fill="currentColor"/></svg>';
  function badgeHTML(p, i) {
    if (p.iptv) return '<div class="badge in">' + PLAY_SVG + 'NA PLAYLIST</div>';
    return '<div class="badge out">FORA DA PLAYLIST' + (i === 0 && p.service ? ' · ' + p.service.toUpperCase() : '') + '</div>';
  }

  // Refaz o cruzamento com a playlist (lista nova ou destaques do cache) e repinta se algum selo mudou
  function rematch() {
    if (!picksOn()) return;
    var list = recs.list, before = list.map(function (p) { return p.iptv ? p.iptv.id : 0; }).join();
    IPTV.matchAll(list, function () {
      if (recs.list !== list) return;
      Menu.setRecs(list);
      if (list.map(function (p) { return p.iptv ? p.iptv.id : 0; }).join() === before) return;
      store('recs', recs);
      setsKey = '';
      paintCards();
    });
  }

  function showSet(kind) {
    var set = sets[kind];
    if (!set) return;
    shown = setPicks[kind];
    cardIdx = Math.min(cardIdx, Math.max(0, shown.length - 1));
    if (set !== activeSet) {
      if (activeSet) activeSet.classList.remove('on');
      set.classList.add('on');
      activeSet = set;
      if (focusedEl && focusedEl.classList.contains('card')) dropFocus();
    }
    clearTimeout(skyTimer);
    if (zone === 'cards' && !shown.length) zone = 'head';      // aba vazia (Fixados sem séries): o foco não fica no aviso
    scrollPins();
    paintSky(skyOf(shown[cardIdx]));
    paintFocus();
  }


  function greeting() {
    var h = new Date().getHours();
    return h >= 5 && h < 12 ? 'Bom dia' : h >= 12 && h < 18 ? 'Boa tarde' : 'Boa noite';
  }

  function openPick(p) {
    if (p.iptv) return openMenu({ detail: { kind: p.iptv.kind, id: p.iptv.id } });
    if (!p.app) return;
    toast('Abrindo ' + p.service + ' · procure por “' + p.title + '”', 3500);
    launch(p.app, p.service);
  }

  // MARK: - Gaveta

  var drawerOpen = false, drawerIdx = 0, drawerEls = [];
  var FALLBACK_INPUTS = [
    { port: 2, appId: 'com.webos.app.hdmi2', name: 'DIRECTV', live: false },
    { port: 3, appId: 'com.webos.app.hdmi3', name: 'PlayStation 5', live: true }
  ];
  var SHORTCUTS = [
    { appId: 'com.palm.app.settings', name: 'Configurações', sub: 'Imagem, som e rede' },
    { appId: 'com.webos.app.browser', name: 'Navegador', sub: 'Web' },
    { appId: 'com.palmdts.devmode', name: 'Developer Mode', sub: 'Renovar (Extend)' }
  ];

  // Nome do aparelho: CEC (osdName) > nome dado pelo controle universal > nome do sinal HDMI
  function inputName(d) {
    var subs = d.subList || [];
    for (var i = 0; i < subs.length; i++) if (subs[i].osdName) return subs[i].osdName;
    if (d.label && !/^HDMI\s?\d$/i.test(d.label)) return d.label;
    for (var j = 0; j < subs.length; j++) if (subs[j].labelName) return subs[j].labelName;
    return d.spdProductDescription || d.label;
  }

  function renderDrawer(inputs) {
    var row = $('drow');
    row.innerHTML = '';
    drawerEls = [];
    inputs.map(function (it) { return { appId: it.appId, name: it.name, sub: 'HDMI ' + it.port, live: it.live, input: true }; })
      .concat(SHORTCUTS.filter(function (s) { return !INSTALLED || installedIds[s.appId] || s.appId === 'com.palm.app.settings'; }))
      .forEach(function (it) {
        var el = document.createElement('div');
        el.className = 'dtile';
        el.innerHTML = '<b></b><span></span>' + (it.input ? '<i class="' + (it.live ? 'live' : '') + '"></i>' : '');
        el.firstChild.textContent = it.name;
        el.children[1].textContent = it.sub;
        el.addEventListener('click', function () { launch(it.appId, it.name); });
        el._item = it;
        drawerEls.push(el);
        row.appendChild(el);
      });
    drawerIdx = Math.min(drawerIdx, drawerEls.length - 1);
    paintFocus();
  }

  function loadInputs() {
    luna('luna://com.webos.service.eim/getAllInputStatus', {}, function (r) {
      var devs = (r && r.devices) || [];
      var list = devs.filter(function (d) { return /^HDMI/.test(d.id) && d.hdmiPlugIn; }).map(function (d) {
        return { port: d.port, appId: d.appId, name: inputName(d), live: !!d.connected };
      });
      if (list.length) { store('inputs', list); renderDrawer(list); }
    });
  }

  function setDrawer(open, idx) {
    drawerOpen = open;
    pageEl.className = open ? 'open' : '';
    if (open) { zone = 'drawer'; drawerIdx = idx || 0; refreshWeather(); refreshPrices(); }
    else zone = 'shelf';
    paintFocus();
  }

  // MARK: - Foco e navegação

  var zone = 'shelf';      // 'head' | 'cards' | 'shelf' | 'drawer'
  var headIdx = 0;
  var tabEls = Array.prototype.slice.call(document.querySelectorAll('.tab'));
  var roundEls = Array.prototype.slice.call(document.querySelectorAll('.round'));
  var shelfEl = $('shelf'), pageEl = $('page'), cardsEl = $('cards');
  var focusedEl = null, paintedZone = null;
  function dropFocus() { if (focusedEl) focusedEl.classList.remove('focus'); focusedEl = null; }

  function headEls() {
    if ($('tabs').style.display === 'none') return roundEls;
    return tabEls.filter(function (t) { return t.style.display !== 'none'; }).concat(roundEls);
  }

  // Só mexe no elemento que perde e no que ganha o foco (nada de varrer a tela a cada tecla)
  function paintFocus() {
    var el = null;
    if (zone === 'head') { var hs = headEls(); headIdx = Math.min(headIdx, hs.length - 1); el = hs[headIdx]; }
    else if (zone === 'cards') el = activeSet ? (activeSet._row || activeSet).children[cardIdx] || null : null;
    else if (zone === 'drawer') el = drawerEls[drawerIdx] || null;
    if (el !== focusedEl) {
      if (focusedEl) focusedEl.classList.remove('focus');
      if (el) el.classList.add('focus');
      focusedEl = el;
    }
    if (zone !== paintedZone) {
      shelfEl.classList.toggle('dim', zone !== 'shelf');
      appnameEl.classList.toggle('on', zone === 'shelf');
      paintedZone = zone;
    }
  }

  // Troca de aba: só alterna o conjunto já montado
  function setTab(i) {
    tabEls.forEach(function (t, k) { t.classList.toggle('on', k === i); });
    tabKind = tabEls[i].getAttribute('data-kind');
    showSet(tabKind);
  }

  var skyTimer = null;
  function move(dx, dy) {
    if (dy) {
      var order = shown.length ? ['head', 'cards', 'shelf'] : ['head', 'shelf'];
      if (zone === 'drawer') { if (dy < 0) setDrawer(false); return; }
      if (zone === 'shelf' && dy > 0) return setDrawer(true);
      var z = order.indexOf(zone) + dy;
      if (z < 0 || z >= order.length) return;
      zone = order[z];
      return paintFocus();
    }
    if (zone === 'shelf') return selectApp(sel + dx);
    if (zone === 'cards') {
      var c = Math.max(0, Math.min(shown.length - 1, cardIdx + dx));
      if (c === cardIdx) return;
      cardIdx = c;
      // na fileira de Fixados o fundo espera a seta parar (cada série é uma foto nova para baixar e borrar)
      clearTimeout(skyTimer);
      if (activeSet && activeSet._row) skyTimer = setTimeout(function () { paintSky(skyOf(shown[cardIdx])); }, 260);
      else paintSky(skyOf(shown[cardIdx]));
      scrollPins();
      return paintFocus();
    }
    if (zone === 'drawer') { drawerIdx = Math.max(0, Math.min(drawerEls.length - 1, drawerIdx + dx)); return paintFocus(); }
    var hs = headEls();
    var h = Math.max(0, Math.min(hs.length - 1, headIdx + dx));
    if (h === headIdx) return;
    headIdx = h;
    if (hs[headIdx].classList.contains('tab')) setTab(tabEls.indexOf(hs[headIdx]));
    paintFocus();
  }

  function activate() {
    if (zone === 'shelf') return openApp(apps[sel]);
    if (zone === 'cards') return shown[cardIdx] && openPick(shown[cardIdx]);
    if (zone === 'drawer') { var it = drawerEls[drawerIdx] && drawerEls[drawerIdx]._item; return it && launch(it.appId, it.name); }
    var el = headEls()[headIdx];
    if (el.classList.contains('tab')) { if (shown.length) { zone = 'cards'; paintFocus(); } return; }
    if (el.getAttribute('data-btn') === 'inputs') return setDrawer(true, 0);
    if (el.getAttribute('data-btn') === 'iptv') return openMenu({ view: 'live' });
    launch('com.palm.app.settings', 'Configurações');
  }

  function back() {
    if (drawerOpen) return setDrawer(false);
    if (zone !== 'shelf') { zone = 'shelf'; return paintFocus(); }
    window.close();
  }

  // Setas: um passo por quadro. Toques separados sempre andam; a repetição de tecla segurada só entra se a fila
  // estiver vazia (a TV repete mais rápido do que desenha, e a seleção continuaria andando depois de soltar).
  var moves = [], moveFrame = 0;
  function queueMove(dx, dy, repeat) {
    if (repeat ? moves.length > 0 : moves.length >= 4) return;
    moves.push([dx, dy, repeat]);
    if (!moveFrame) moveFrame = requestAnimationFrame(drainMoves);
  }
  function drainMoves() {
    moveFrame = 0;
    var m = moves.shift();
    if (m) move(m[0], m[1]);
    if (moves.length) moveFrame = requestAnimationFrame(drainMoves);
  }

  // OK segurado na prateleira (0,8 s) fixa o app no começo
  var okDownAt = 0, okHandled = false;

  document.addEventListener('keydown', function (e) {
    // aviso do timer para dormir e do lembrete: valem em qualquer tela, até com o protetor ligado
    if (Sleep.key(e.keyCode, e.repeat) || Reminders.key(e.keyCode, e.repeat)) { e.preventDefault(); return; }
    if (wakeFromSaver()) { e.preventDefault(); return; }
    // player e menu IPTV: OK no keydown (não há OK segurado lá)
    // número do canal antes do player: vale também na tela cheia do ao vivo
    if (Menu.isOpen() && Menu.numKey(e.keyCode, e.repeat)) { e.preventDefault(); return; }
    if (Player.mode() === 'full') { Player.key(e.keyCode, e.repeat); e.preventDefault(); return; }
    if (Menu.isOpen()) { if (Menu.key(e.keyCode, e.repeat)) e.preventDefault(); return; }
    switch (e.keyCode) {
    case KEY.LEFT: queueMove(-1, 0, e.repeat); break;
    case KEY.RIGHT: queueMove(1, 0, e.repeat); break;
    case KEY.UP: queueMove(0, -1, e.repeat); break;
    case KEY.DOWN: queueMove(0, 1, e.repeat); break;
    case KEY.OK:
      if (!okDownAt) { okDownAt = Date.now(); okHandled = false; }
      else if (zone === 'shelf' && !okHandled && Date.now() - okDownAt > 800) { okHandled = true; pinApp(); }
      break;
    case KEY.BACK: case KEY.ESC: moves.length = 0; back(); break;
    default: return;
    }
    e.preventDefault();
  });
  document.addEventListener('keyup', function (e) {
    if (e.keyCode >= 37 && e.keyCode <= 40) { moves = moves.filter(function (m) { return !m[2]; }); return; }   // soltou: some só a repetição
    if (e.keyCode !== KEY.OK || !okDownAt) return;
    var held = Date.now() - okDownAt;
    okDownAt = 0;
    if (okHandled) return;
    if (zone === 'shelf' && held > 800) pinApp(); else activate();
  });

  // Controle de videogame já conectado (layout "standard"): ✕=0 ◯=1 L1=4 R1=5 D-pad=12..15, analógico esquerdo.
  // Sem conexão automática: o controle precisa ser pareado pela própria TV. Lido a cada quadro só enquanto há um.
  var pad = { running: false, held: {}, next: {} };
  var PAD_MAP = { 12: [0, -1], 13: [0, 1], 14: [-1, 0], 15: [1, 0], 4: [0, -1], 5: [0, 1] };
  var PAD_CODES = [0, 1, 4, 5, 12, 13, 14, 15];

  function padAction(code) {
    if (wakeFromSaver()) return;
    resetIdle();
    var mapped = { 0: KEY.OK, 1: KEY.BACK, 12: KEY.UP, 13: KEY.DOWN, 14: KEY.LEFT, 15: KEY.RIGHT }[code];
    if (Player.mode() === 'full') return mapped && Player.key(mapped, false);
    if (Menu.isOpen()) return mapped && Menu.key(mapped, false);
    if (code === 0) return activate();
    if (code === 1) return back();
    var m = PAD_MAP[code];
    if (m) move(m[0], m[1]);
  }

  function padLoop() {
    var gps = navigator.getGamepads ? navigator.getGamepads() : [];
    var gp = null;
    for (var i = 0; i < gps.length; i++) if (gps[i] && gps[i].connected) { gp = gps[i]; break; }
    if (!gp || document.hidden) { pad.running = false; return; }
    var now = Date.now();
    var ax = gp.axes[0] || 0, ay = gp.axes[1] || 0;
    for (var k = 0; k < PAD_CODES.length; k++) {
      var code = PAD_CODES[k];
      var down = (gp.buttons[code] && gp.buttons[code].pressed) ||
        (code === 14 && ax < -0.6) || (code === 15 && ax > 0.6) || (code === 12 && ay < -0.6) || (code === 13 && ay > 0.6);
      if (down && !pad.held[code]) { padAction(code); pad.next[code] = now + 380; }
      else if (down && code >= 12 && now >= pad.next[code]) { padAction(code); pad.next[code] = now + 110; }
      pad.held[code] = down;
    }
    requestAnimationFrame(padLoop);
  }
  function startPad() { if (!pad.running) { pad.running = true; padLoop(); } }
  window.addEventListener('gamepadconnected', function () { toast('Controle conectado'); startPad(); });
  startPad();

  // MARK: - Protetor de tela

  var SAVER_MS = Math.max(1, +CFG.screensaver_minutes || 5) * 60000;
  var idleTimer = null, saverOn = false, slideTimer = null, slideI = 0, slideEls = [];

  // o cursor do Magic Remote dispara mousemove sem parar: o relógio do protetor é reiniciado no máximo 1x por segundo
  var idleAt = 0;
  function resetIdle() {
    var now = Date.now();
    if (now - idleAt < 1000 && idleTimer) return;
    idleAt = now;
    clearTimeout(idleTimer);
    if (!document.hidden) idleTimer = setTimeout(startSaver, SAVER_MS);
  }
  ['keydown', 'mousemove', 'click'].forEach(function (ev) { document.addEventListener(ev, resetIdle, true); });

  function saverPicks() {
    if (!picksOn()) return [];
    var out = [], seen = {};
    current('').concat(current('movie'), current('tv'), recs.list).forEach(function (p) {
      var f = franchise(p.title);
      if (!seen[f]) { seen[f] = 1; out.push(p); }
    });
    return out;
  }

  function startSaver() {
    if (saverOn || document.hidden) return;
    if (Player.mode()) { idleTimer = setTimeout(startSaver, SAVER_MS); return; }
    saverOn = true;
    $('saver').className = 'on';
    slideI = 0;
    tickSaver();
    nextSlide();
  }

  function nextSlide() {
    clearTimeout(slideTimer);
    var list = saverPicks();
    $('sCap').style.display = list.length ? '' : 'none';
    if (!list.length || !saverOn) return;
    var p = list[slideI++ % list.length];
    var url = IMG + 'w1280' + p.backdrop;
    var im = new Image();
    im.onload = function () {
      if (!saverOn) return;
      var el = document.createElement('div');
      el.className = 'slide ' + (slideI % 2 ? 'zin' : 'zout');
      el.style.backgroundImage = 'url("' + url + '")';
      $('slides').appendChild(el);
      slideEls.push(el);
      setTimeout(function () { el.classList.add('on'); }, 50);
      while (slideEls.length > 2) { var old = slideEls.shift(); setTimeout(function (o) { return function () { o.parentNode && o.parentNode.removeChild(o); }; }(old), 3200); }
      var cap = $('sCap');
      cap.classList.add('out');
      setTimeout(function () {
        $('sKick').textContent = period();
        $('sTitle').textContent = p.title;
        $('sMeta').textContent = p.meta || '';
        cap.classList.remove('out');
      }, 600);
      slideTimer = setTimeout(nextSlide, 30000);
    };
    im.onerror = function () { slideTimer = setTimeout(nextSlide, 2000); };
    im.src = url;
  }

  function tickSaver() {
    var d = new Date(), cur = weather && weather.data && weather.data.current;
    $('sTime').textContent = hhmm(d);
    $('sDate').textContent = longDate(d) + (cur ? ' · ' + Math.round(cur.temperature_2m) + '°' : '');
  }

  // Qualquer tecla só acorda (como no Apple TV); devolve true se estava no protetor
  function wakeFromSaver() {
    if (!saverOn) return false;
    saverOn = false;
    clearTimeout(slideTimer);
    $('saver').className = '';
    setTimeout(function () { if (!saverOn) { $('slides').innerHTML = ''; slideEls = []; } }, 1300);
    resetIdle();
    return true;
  }

  // MARK: - Aberto pelo agendamento ou pelo aviso

  // lembrete: abre o menu e o canal em tela cheia
  function watchChannel(id) {
    wakeFromSaver();
    Reminders.seen(id);
    if (!Menu.isOpen()) openMenu({ view: 'live' });
    Menu.watch(id);
  }
  Reminders.onWatch(watchChannel);

  // params: { sono: hora marcada } (timer para dormir), { aviso: lembrete } (agendamento do lembrete) ou
  // { lembrete: id do canal } (clique no aviso do sistema). Com handlesRelaunch no appinfo, o Início reaberto não vem
  // para a frente sozinho: só o aviso do lembrete fica em segundo plano; o resto (inclusive o ícone na Home) chama activate().
  // Aviso com o Início fechado pela TV: ele abre na frente; mostra o aviso do sistema e devolve a tela ao app anterior.
  function handleLaunch(p, relaunch) {
    p = p || {};
    if (p.aviso && !relaunch) { Reminders.fire(p.aviso, p.fase, true); return TVCtl.deactivate(); }
    if (p.aviso) return Reminders.fire(p.aviso, p.fase, document.hidden);
    if (p.sono) {
      // aberto do zero pela TV também estava atrás de outro app
      var shown = Sleep.fromSchedule(+p.sono, !relaunch || document.hidden);
      if (shown && relaunch) TVCtl.activate();
      else if (!shown && !relaunch) TVCtl.deactivate();
      return;
    }
    if (relaunch) TVCtl.activate();
    if (p.lembrete) watchChannel(p.lembrete);
  }
  document.addEventListener('webOSRelaunch', function (e) { handleLaunch(e.detail, true); });

  // MARK: - Ciclo

  function tick() {
    var big = $('bigTime');
    if (big) big.textContent = hhmm(new Date());
    paintStatus();
    if (saverOn) tickSaver();
  }

  function refreshAll() { refreshWeather(); refreshPrices(); refreshRecs(); }

  // Ao voltar para o launcher: prateleira em foco, gaveta fechada, dados atualizados
  document.addEventListener('visibilitychange', function () {
    if (document.hidden) { clearTimeout(idleTimer); wakeFromSaver(); clearTimeout(idleTimer); if (Player.mode()) Player.stop(); return; }
    if (drawerOpen) setDrawer(false);
    if (!Menu.isOpen()) zone = 'shelf';
    paintFocus();
    tick();
    loadInputs();
    refreshAll();
    paintCards();
    resetIdle();
  });

  buildShelf();
  var startId = store('selId');
  var startIdx = 0;
  for (var i = 0; i < apps.length; i++) if (apps[i].id === startId) startIdx = i;
  selectApp(startIdx);
  renderDrawer(store('inputs') || FALLBACK_INPUTS);
  paintCards();
  paintInfo();
  loadInputs();
  refreshAll();
  tick();
  resetIdle();
  setInterval(tick, 15000);
  setInterval(refreshAll, 60000);
  setTimeout(rematch, 4000);
  handleLaunch(TVCtl.launchParams());

  // depuração no navegador do Mac: InicioDebug.saver()
  window.InicioDebug = { saver: startSaver };
})();
